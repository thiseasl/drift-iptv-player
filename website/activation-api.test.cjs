const assert = require("node:assert/strict");
const test = require("node:test");
const { callFunction } = require("./activation-api.js");

test("sends authenticated JSON and returns a successful response", async () => {
  let request;
  const result = await callFunction(
    "https://drift.example",
    "public-key",
    "pairing-inspect",
    { token: "pairing-token" },
    100,
    async (url, init) => {
      request = { url, init };
      return new Response(JSON.stringify({ deviceId: "DRFT-1234" }), { status: 200 });
    }
  );
  assert.equal(request.url, "https://drift.example/functions/v1/pairing-inspect");
  assert.equal(request.init.method, "POST");
  assert.equal(request.init.headers.apikey, "public-key");
  assert.equal(request.init.headers.Authorization, "Bearer public-key");
  assert.equal(request.init.body, JSON.stringify({ token: "pairing-token" }));
  assert.deepEqual(result, { deviceId: "DRFT-1234" });
});

test("rejects placeholder website configuration before calling the network", async () => {
  await assert.rejects(
    callFunction("https://YOUR_PROJECT_REF.supabase.co", "YOUR_SUPABASE_ANON_KEY", "pairing-start", {}, 100, async () => {
      throw new Error("network should not be used");
    }),
    /not configured yet/
  );
});

test("surfaces server errors without hiding the useful message", async () => {
  await assert.rejects(
    callFunction("https://drift.example", "public-key", "checkout-create", {}, 100, async () =>
      new Response(JSON.stringify({ message: "Website checkout is disabled." }), { status: 403 })
    ),
    /Website checkout is disabled/
  );
});

test("rejects invalid JSON responses", async () => {
  await assert.rejects(
    callFunction("https://drift.example", "public-key", "pairing-status", {}, 100, async () =>
      new Response("not-json", { status: 200 })
    ),
    /invalid response/
  );
});

test("aborts stalled activation requests", async () => {
  await assert.rejects(
    callFunction("https://drift.example", "public-key", "pairing-status", {}, 5, (_url, init) =>
      new Promise((_resolve, reject) => {
        init.signal.addEventListener("abort", () => reject(new Error("aborted")), { once: true });
      })
    ),
    /timed out/
  );
});

test("aborts while reading a stalled activation response body", async () => {
  await assert.rejects(
    callFunction("https://drift.example", "public-key", "pairing-status", {}, 5, async (_url, init) => {
      const body = new ReadableStream({
        start(controller) {
          init.signal.addEventListener("abort", () => controller.error(new Error("aborted")), { once: true });
        }
      });
      return new Response(body, { status: 200 });
    }),
    /timed out/
  );
});
