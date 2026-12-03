import assert from "node:assert/strict";
import test from "node:test";
import { parseOptions, runSmoke } from "./companion_smoke.mjs";

test("requires an exact target, a local endpoint and all-or-none install inputs", () => {
  const target = ["--serial", "EXAMPLE01", "--transport", "192.168.10.20:5555"];
  assert.equal(parseOptions(target).endpoint, "http://192.168.10.20:47876/v1/gateway");
  assert.throws(() => parseOptions(["--serial", "EXAMPLE01"]), /endpoint/);
  assert.throws(() => parseOptions([...target, "--endpoint", "http://203.0.113.1:47876/v1/gateway"]), /private IPv4/);
  assert.throws(() => parseOptions([...target, "--apk", "fixture.apk"]), /together/);
});

test("leaves a pre-existing companion session alone", async () => {
  const calls = [];
  await assert.rejects(runSmoke({}, {
    cli: command => { calls.push(command); return { data: { active: true } }; },
    record() {},
  }), /session-already-active/);
  assert.deepEqual(calls, ["status"]);
});

test("attempts stop after an ambiguous start without replaying it", async () => {
  const calls = [];
  let active = false;
  const cli = command => {
    calls.push(command);
    if (command === "status") return { data: { active } };
    if (command === "start") { active = true; throw Error("status-not-confirmed"); }
    if (command === "stop-session") { active = false; return { data: { stopped: true } }; }
    return { data: {} };
  };
  await assert.rejects(runSmoke({}, { cli, record() {} }), /status-not-confirmed/);
  assert.deepEqual(calls, ["status", "pregrant", "start", "stop-session", "status"]);
});

test("attempts stop when selective enrollment cleanup fails", async () => {
  const calls = [];
  let active = false;
  const cli = (command, ...args) => {
    calls.push([command, ...args]);
    if (command === "status") return { data: { active, has_enrollment: true } };
    if (command === "start") { active = true; return { data: { active, ready: true, has_enrollment: true } }; }
    if (command === "stop-session") { active = false; return { data: { stopped: true } }; }
    if (command === "forget-browser") throw Error("revoke-unavailable");
    return { data: {} };
  };
  const id = "1".repeat(32);
  await assert.rejects(runSmoke({}, {
    cli, record() {},
    pair: async allow => allow ? { controller: id } : null,
    verifySaved: async () => { throw Error("signed-status-failed"); },
  }), error => error.errors?.map(e => e.message).join(",") === "signed-status-failed,revoke-unavailable");
  assert.ok(calls.some(args => args.join(" ") === `forget-browser --controller-id ${id}`));
  assert.deepEqual(calls.at(-2), ["stop-session"]);
  assert.deepEqual(calls.at(-1), ["status"]);
});
