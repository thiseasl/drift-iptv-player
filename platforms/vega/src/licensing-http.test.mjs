import assert from "node:assert/strict";
import test from "node:test";
import { postJson } from "./licensing-http.ts";

const headers = { apikey: "public-test-key", "Content-Type": "application/json" };

test("POSTs JSON and parses a successful response", async () => {
  let request;
  const result = await postJson<{ access_token: string }>(
    "https://drift.example/auth",
    { grant_type: "anonymous" },
    headers,
    "DRIFT sign-in",
    100,
    async (_input, init) => {
      request = init;
      return new Response(JSON.stringify({ access_token: "test-token" }), { status: 200 });
    },
  );

  assert.deepEqual(result, { access_token: "test-token" });
  assert.equal(request?.method, "POST");
  assert.equal(request?.body, JSON.stringify({ grant_type: "anonymous" }));
  assert.equal(request?.headers?.apikey, "public-test-key");
});

test("surfaces a safe server error message", async () => {
  await assert.rejects(
    postJson("https://drift.example/auth", {}, headers, "DRIFT sign-in", 100, async () =>
      new Response(JSON.stringify({ msg: "Anonymous sign-in is disabled." }), { status: 400 }),
    ),
    /Anonymous sign-in is disabled/,
  );
});

test("rejects a successful response containing invalid JSON", async () => {
  await assert.rejects(
    postJson("https://drift.example/auth", {}, headers, "DRIFT sign-in", 100, async () =>
      new Response("not-json", { status: 200 }),
    ),
    /invalid response/,
  );
});

test("aborts a request that exceeds its timeout", async () => {
  await assert.rejects(
    postJson("https://drift.example/auth", {}, headers, "DRIFT sign-in", 5, (_input, init) =>
      new Promise((_resolve, reject) => {
        init?.signal?.addEventListener("abort", () => reject(new Error("aborted")), { once: true });
      }),
    ),
    /timed out after 1 seconds/,
  );
});

test("aborts while reading a stalled response body", async () => {
  await assert.rejects(
    postJson("https://drift.example/auth", {}, headers, "DRIFT sign-in", 5, async (_input, init) => {
      const body = new ReadableStream({
        start(controller) {
          init?.signal?.addEventListener("abort", () => controller.error(new Error("aborted")), { once: true });
        },
      });
      return new Response(body, { status: 200 });
    }),
    /timed out after 1 seconds/,
  );
});
