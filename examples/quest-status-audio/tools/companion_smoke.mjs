import { execFileSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { CompanionController } from "../browser/controller.js";
import { endpoint, openGateway } from "../browser/quest-link.js";
import { pairPhone } from "../browser/vendor/quest-pairing.js";

const CLI = fileURLToPath(new URL("./companion_cli.py", import.meta.url));
const ORIGIN = "http://127.0.0.1:8765";

export function parseOptions(args) {
  const { values } = parseArgs({ args, options: {
    adb: { type: "string", default: "adb" },
    serial: { type: "string" },
    transport: { type: "string" },
    endpoint: { type: "string" },
    python: { type: "string", default: "python" },
    qfm: { type: "string" },
    apk: { type: "string" },
    sha256: { type: "string" },
  } });
  if (!values.serial) throw Error("--serial is required");
  const ip = /^((?:[0-9]{1,3}\.){3}[0-9]{1,3}):[0-9]{1,5}$/.exec(values.transport ?? "")?.[1];
  if (!ip && !values.endpoint) throw Error("--endpoint is required without an IPv4 ADB transport");
  const url = endpoint(values.endpoint ?? ("http://" + ip + ":47876/v1/gateway"));
  const install = values.qfm || values.apk || values.sha256;
  if (install && !(values.qfm && values.apk && values.sha256)) {
    throw Error("--qfm, --apk and --sha256 must be supplied together");
  }
  return { ...values, endpoint: url, install: Boolean(install) };
}

function requireCheck(result, code) {
  if (!result) throw Error(code);
}

function safeCode(error) {
  const code = error?.message;
  return typeof code === "string" && /^[a-z][a-z0-9-]{2,79}$/.test(code) ? code : "unexpected-error";
}

function makeCli({ adb, python, serial, transport }) {
  const base = ["--adb", adb, "--serial", serial];
  if (transport) base.push("--transport", transport);
  return (command, ...args) => {
    let output;
    let failed = false;
    try {
      output = execFileSync(python, [CLI, ...base, command, ...args], {
        encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], windowsHide: true,
        timeout: command === "install" ? 185_000 : 60_000, maxBuffer: 64 * 1024,
      });
    } catch (error) {
      failed = true;
      output = error.stdout;
    }
    let reply;
    try { reply = JSON.parse(output); }
    catch { throw Error(command + "-receipt-unavailable"); }
    if (failed || reply.command !== command || reply.outcome !== "confirmed") {
      throw Error(command + "-" + safeCode({ message: reply.error }));
    }
    return reply;
  };
}

function memoryStorage() {
  const items = new Map();
  return {
    getItem: key => items.get(key) ?? null,
    setItem: (key, value) => items.set(key, value),
    removeItem: key => items.delete(key),
  };
}

async function publicIdentity(fetcher, address) {
  const response = await fetcher(address, { signal: AbortSignal.timeout(6000), redirect: "error" });
  requireCheck(response.ok && response.body, "lan-identity-unavailable");
  const reader = response.body.getReader();
  const buffer = new Uint8Array(8192);
  let length = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) return JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(buffer.subarray(0, length)));
      requireCheck(length + value.length <= buffer.length, "lan-identity-too-large");
      buffer.set(value, length);
      length += value.length;
    }
  } finally { await reader.cancel().catch(() => {}); }
}

function lanChecks(address, cli) {
  const fetcher = async (url, options = {}) => {
    requireCheck(url === address, "unexpected-lan-endpoint");
    const headers = new Headers(options.headers);
    headers.set("Origin", ORIGIN);
    const response = await fetch(url, { ...options, headers, redirect: "error" });
    requireCheck(response.headers.get("Access-Control-Allow-Origin") === ORIGIN, "lan-origin-unconfirmed");
    return response;
  };
  return {
    async pair(allow) {
      const metadata = await publicIdentity(fetcher, address);
      const gateway = await openGateway(address, { installation: metadata.device,
        signal: AbortSignal.timeout(6500), fetcher });
      let decided = false;
      let ticket;
      try {
        ticket = await pairPhone({ owner: gateway.owner, transport: gateway.pairing,
          phoneName: "Quest companion smoke test",
          onCode: async ({ code, pairingId }) => {
            const prompt = cli("pairing-status").data;
            requireCheck(prompt.pending === true && prompt.pairing_id === pairingId
              && prompt.comparison_digits === code, "pairing-digits-mismatch");
            const args = ["--pairing-id", pairingId];
            if (allow) args.push("--comparison-digits", code);
            const decision = cli(allow ? "pairing-approve" : "pairing-reject", ...args).data;
            requireCheck(decision[allow ? "confirmed" : "rejected"] === true, "pairing-decision-unconfirmed");
            decided = true;
            return true;
          } });
      } catch (error) {
        if (!allow && decided) return null;
        if (decided) throw Error("approved-enrollment-outcome-unknown");
        throw error;
      }
      requireCheck(allow && decided && ticket, "unexpected-pairing-result");
      return ticket;
    },
    async verifySaved(ticket, revoked = false) {
      const enrollmentStorage = memoryStorage();
      const makeController = () => new CompanionController({
        bluetooth: undefined, storage: memoryStorage(), enrollmentStorage, fetcher,
      });
      makeController().remember({ device: ticket.device, address,
        enrollment: { controller: ticket.controller, key: ticket.key } });
      const client = makeController();
      try {
        await client.reconnect({ immediate: true });
        requireCheck(revoked
          ? client.state.phase === "disconnected" && client.state.note.includes("enrollment was rejected")
          : client.state.phase === "connected" && client.state.detailsStatus === "current",
        revoked ? "revoked-enrollment-still-works" : "saved-enrollment-unconfirmed");
      } finally { client.disconnect(); }
    },
  };
}

function confirmedEffect(reply, requestId, opcode, playback) {
  return reply.request_id === requestId && reply.data.opcode === opcode
    && reply.data.result === 0 && reply.data.playback === playback;
}

export async function runSmoke(options, { cli, pair, verifySaved, record }) {
  if (options.install) {
    cli("install", "--qfm", options.qfm, "--apk", options.apk, "--sha256", options.sha256);
    record("installed-bytes-verified");
  }
  requireCheck(cli("status").data.active === false, "session-already-active");
  cli("pregrant");
  record("permissions-verified");

  const failures = [];
  let ticket;
  let priorEnrollment;
  try {
    const ready = cli("start").data;
    requireCheck(ready.active === true && ready.ready === true, "start-unconfirmed");
    priorEnrollment = ready.has_enrollment;
    requireCheck(typeof priorEnrollment === "boolean", "enrollment-state-unconfirmed");
    record("session-ready");

    requireCheck(await pair(false) === null, "pairing-rejection-unconfirmed");
    requireCheck(cli("status").data.has_enrollment === priorEnrollment, "enrollment-changed-after-rejection");
    record("pairing-rejected");

    ticket = await pair(true);
    await verifySaved(ticket);
    record("pairing-and-signed-lan-status-confirmed");

    const play = randomBytes(16).toString("hex");
    const stop = randomBytes(16).toString("hex");
    requireCheck(confirmedEffect(cli("identify", "--request-id", play), play, 2, 1), "play-unconfirmed");
    requireCheck(confirmedEffect(cli("stop-playback", "--request-id", stop), stop, 3, 2), "stop-unconfirmed");
    requireCheck(confirmedEffect(cli("receipt", "--request-id", play), play, 2, 1), "play-receipt-unconfirmed");
    record("play-stop-and-receipt-confirmed");

    cli("stop-session");
    requireCheck(cli("status").data.active === false, "restart-stop-unconfirmed");
    requireCheck(cli("start").data.ready === true, "restart-start-unconfirmed");
    await verifySaved(ticket);
    record("saved-enrollment-reconnected-after-restart");
  } catch (error) {
    failures.push(error);
  }
  if (ticket) {
    try {
      if (!cli("status").data.active) cli("start");
      requireCheck(cli("forget-browser", "--controller-id", ticket.controller).data.forgotten === true,
        "test-enrollment-removal-unconfirmed");
      requireCheck(cli("status").data.has_enrollment === priorEnrollment, "prior-enrollment-state-changed");
      await verifySaved(ticket, true);
      record("test-enrollment-removed");
    } catch (error) {
      failures.push(error);
    }
  }
  try {
    cli("stop-session");
    requireCheck(cli("status").data.active === false, "cleanup-stop-unconfirmed");
    record("session-stopped");
  } catch (error) {
    failures.push(error);
  }
  if (failures.length === 1) throw failures[0];
  if (failures.length) throw new AggregateError(failures);
}

async function main(args) {
  if (args.length === 1 && args[0] === "--help") {
    console.log("Usage: node companion_smoke.mjs --serial SERIAL [--adb PATH] [--transport IP:PORT] [--endpoint URL]");
    console.log("Optional provisioning: --qfm PATH --apk PATH --sha256 SHA256. Installs without replacing an existing APK.");
    return;
  }
  let options;
  try { options = parseOptions(args); }
  catch {
    console.error(JSON.stringify({ outcome: "rejected", error: "invalid-options", help: "--help" }));
    process.exitCode = 2;
    return;
  }
  const record = check => console.log(JSON.stringify({ check }));
  const cli = makeCli(options);
  try {
    await runSmoke(options, { cli, record, ...lanChecks(options.endpoint, cli) });
    console.log(JSON.stringify({ outcome: "confirmed" }));
  } catch (error) {
    const errors = error instanceof AggregateError ? error.errors : [error];
    console.error(JSON.stringify({ outcome: "failed", errors: errors.map(safeCode) }));
    process.exitCode = 1;
  }
}

if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  await main(process.argv.slice(2));
}
