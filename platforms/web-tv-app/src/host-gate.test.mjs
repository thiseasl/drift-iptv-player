import assert from "node:assert/strict";
import test from "node:test";
import { detectSupportedPlayerHost, resolveSupportedPlayerHost } from "./host-gate.ts";

test("desktop and phone browsers are rejected", async () => {
  assert.equal(detectSupportedPlayerHost({ location: { hostname: "localhost" } }), null);
  assert.equal(detectSupportedPlayerHost({
    chrome: {},
    location: { hostname: "drift.local" },
  }), null);
  assert.equal(detectSupportedPlayerHost({
    chrome: { webview: {} },
    location: { hostname: "localhost" },
  }), null);
  assert.equal(await resolveSupportedPlayerHost({
    navigator: { userAgent: "Mozilla/5.0 Chrome/122.0.0.0 Safari/537.36" },
    location: { hostname: "localhost" },
  }), null);
  assert.equal(await resolveSupportedPlayerHost({
    navigator: { userAgent: "Mozilla/5.0 WhaleTV/2.0" },
  }, {
    loadWhaleDeviceInfo: async () => ({ Channel: { appStore: "unknown" }, Product: { platform: "unknown" } }),
  }), null);
  assert.equal(await resolveSupportedPlayerHost({
    navigator: { userAgent: "Mozilla/5.0 TitanOS/3.0" },
  }, {
    loadTitanSdk: async () => false,
  }), null);
});

test("packaged Tizen, webOS and Windows shells are accepted", () => {
  assert.equal(detectSupportedPlayerHost({ tizen: {} }), "tizen");
  assert.equal(detectSupportedPlayerHost({ webapis: { avplay: {} } }), "tizen");
  assert.equal(detectSupportedPlayerHost({ webOSSystem: {} }), "webos");
  assert.equal(detectSupportedPlayerHost({ PalmSystem: {} }), "webos");
  assert.equal(detectSupportedPlayerHost({
    chrome: { webview: {} },
    location: { hostname: "drift.local" },
  }), "windows");
});

test("VIDAA, Whale TV and Titan OS TV runtimes are accepted", async () => {
  assert.equal(detectSupportedPlayerHost({ Hisense_GetModelName: () => "55U6" }), "vidaa");
  assert.equal(detectSupportedPlayerHost({ Hisense_GetDeviceID: () => "device" }), "vidaa");
  assert.equal(await resolveSupportedPlayerHost({
    navigator: { userAgent: "Mozilla/5.0 WhaleTV/2.0" },
  }, {
    loadWhaleDeviceInfo: async () => ({ Channel: { appStore: "Zeasn" }, Product: { platform: "WHALE" } }),
  }), "whale");
  assert.equal(await resolveSupportedPlayerHost({
    navigator: { userAgent: "Mozilla/5.0 TitanOS/3.0" },
  }, {
    loadTitanSdk: async () => true,
  }), "titan");
});
