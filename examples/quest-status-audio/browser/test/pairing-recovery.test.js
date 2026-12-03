import assert from "node:assert/strict";
import test from "node:test";
import { openGateway } from "../quest-link.js";
import { pairPhone } from "../vendor/quest-pairing.js";
import { makeQuest } from "./fake-quest.js";

const address = "http://192.168.7.20:47876/v1/gateway";
const installation = "a1".repeat(16);

async function pairingTrial(intercept, { abort = new AbortController(), headsetApproved = true } = {}) {
  const quest = makeQuest({ epoch: "37".repeat(16), headsetApproved });
  const { owner, pairing: transport } = await openGateway(address, {
    installation, signal: abort.signal, fetcher: quest.fetcher,
  });
  const requests = [];
  let confirmations = 0;
  const result = pairPhone({ owner, signal: abort.signal, wait: async () => {},
    onCode: ({ code }) => {
      assert.equal(code, quest.comparisonDigits);
      confirmations++;
      return true;
    },
    transport: { request(body, signal) {
      requests.push(body);
      return intercept(body, () => transport.request(body, signal), quest);
    } },
  });
  return { quest, result, requests, get confirmations() { return confirmations; } };
}

function fromConfirmation(requests) {
  return requests.slice(requests.findIndex(body => body.action === "pair-confirm"));
}

test("a lost approval reply recovers the original approved ticket through status", async () => {
  const trial = await pairingTrial(async (body, send) => {
    const response = await send();
    if (body.action !== "pair-confirm") return response;
    assert.equal((await response.json()).state, "approved");
    throw new TypeError("Network interrupted after approval");
  });
  assert.equal((await trial.result).controller, "2a".repeat(16));
  assert.equal(trial.quest.pairingCount, 1);
  assert.equal(trial.confirmations, 1);
  const recovered = fromConfirmation(trial.requests);
  assert.deepEqual(recovered.map(body => body.action), ["pair-confirm", "pair-status"]);
  assert.equal(recovered[0].pairing_id, recovered[1].pairing_id);
});

test("a lost confirmation request is repeated exactly once after a pending observation", async () => {
  let first = true;
  const trial = await pairingTrial((body, send) => {
    if (body.action === "pair-confirm" && first) {
      first = false;
      throw new TypeError("Network interrupted before delivery");
    }
    return send();
  });
  assert.equal((await trial.result).controller, "2a".repeat(16));
  assert.equal(trial.quest.pairingCount, 1);
  assert.equal(trial.confirmations, 1);
  const recovered = fromConfirmation(trial.requests);
  assert.deepEqual(recovered.map(body => body.action), ["pair-confirm", "pair-status", "pair-confirm"]);
  assert.deepEqual(recovered[0], recovered[2]);
});

test("an interrupted status body after confirmation recovers through the next status", async () => {
  let interrupted = false;
  const trial = await pairingTrial(async (body, send, quest) => {
    if (body.action !== "pair-status" || !quest.browserApproved || interrupted) return send();
    quest.approveOnHeadset();
    assert.equal((await (await send()).json()).state, "approved");
    interrupted = true;
    return new Response(new ReadableStream({ start(controller) {
      controller.error(new TypeError("Network interrupted while reading the reply"));
    } }));
  }, { headsetApproved: false });
  assert.equal((await trial.result).controller, "2a".repeat(16));
  assert.deepEqual(fromConfirmation(trial.requests).map(body => body.action),
    ["pair-confirm", "pair-status", "pair-status"]);
});

test("unreachable approval recovery ends with an explicit unknown outcome", async () => {
  let disconnected = false;
  const trial = await pairingTrial(async (body, send) => {
    if (body.action === "pair-confirm") {
      assert.equal((await (await send()).json()).state, "approved");
      disconnected = true;
    }
    if (disconnected) throw new TypeError("Network unavailable");
    return send();
  });
  await assert.rejects(trial.result, /pairing approval outcome unknown/i);
  assert.equal(trial.quest.pairingCount, 1);
  assert.deepEqual(fromConfirmation(trial.requests).map(body => body.action),
    ["pair-confirm", "pair-status", "pair-status", "pair-cancel"]);
});

test("explicit rejection, malformed replies, and operator abort do not retry confirmation", async t => {
  for (const [label, respond, error] of [
    ["rejection", () => new Response(null, { status: 403 }), /could not accept/],
    ["malformed reply", () => new Response("{"), SyntaxError],
    ["operator abort", abort => { abort.abort(); throw new TypeError("Transport closed"); }, { name: "AbortError" }],
  ]) {
    await t.test(label, async () => {
      const abort = new AbortController();
      const trial = await pairingTrial((body, send) => body.action === "pair-confirm" ? respond(abort) : send(), { abort });
      await assert.rejects(trial.result, error);
      assert.deepEqual(fromConfirmation(trial.requests).map(body => body.action), ["pair-confirm", "pair-cancel"]);
    });
  }
});
