import test from "node:test";
import assert from "node:assert/strict";
import { loadOrMigrateLicensingSession } from "./licensing-session.ts";

const valid = JSON.stringify({ access_token: "access", refresh_token: "refresh" });

function persistence(overrides = {}) {
  const events = [];
  const state = {
    secure: null,
    legacy: null,
    ensureSecureStorage: async () => { events.push("ensure"); },
    readSecureSession: async () => { events.push("read-secure"); return state.secure; },
    writeSecureSession: async (value) => { events.push("write-secure"); state.secure = value; },
    readLegacySession: async () => { events.push("read-legacy"); return state.legacy; },
    removeLegacySession: async () => { events.push("remove-legacy"); state.legacy = null; },
    ...overrides,
  };
  return { state, events };
}

test("migrates plaintext only after encrypted persistence succeeds", async () => {
  const store = persistence();
  store.state.legacy = valid;
  const session = await loadOrMigrateLicensingSession(store.state);
  assert.equal(session.refresh_token, "refresh");
  assert.deepEqual(store.events, ["ensure", "read-secure", "read-legacy", "write-secure", "remove-legacy"]);
  assert.equal(store.state.legacy, null);
  assert.equal(JSON.parse(store.state.secure).refresh_token, "refresh");
});

test("retains the legacy session if encrypted persistence fails", async () => {
  const store = persistence({
    writeSecureSession: async () => { throw new Error("keystore locked"); },
  });
  store.state.legacy = valid;
  await assert.rejects(loadOrMigrateLicensingSession(store.state), /keystore locked/);
  assert.equal(store.state.legacy, valid);
  assert.equal(store.events.includes("remove-legacy"), false);
});

test("never falls back to plaintext when encrypted session authentication fails", async () => {
  const store = persistence({
    readSecureSession: async () => { throw new Error("GCM authentication failed"); },
  });
  store.state.legacy = valid;
  await assert.rejects(loadOrMigrateLicensingSession(store.state), /GCM authentication failed/);
  assert.equal(store.events.includes("remove-legacy"), false);
});

test("removes a stale plaintext copy after an encrypted session is available", async () => {
  const store = persistence();
  store.state.secure = valid;
  store.state.legacy = valid;
  const session = await loadOrMigrateLicensingSession(store.state);
  assert.equal(session.refresh_token, "refresh");
  assert.equal(store.state.legacy, null);
  assert.deepEqual(store.events, ["ensure", "read-secure", "read-legacy", "remove-legacy"]);
});

test("returns null for a first launch without creating an identity", async () => {
  const store = persistence();
  assert.equal(await loadOrMigrateLicensingSession(store.state), null);
  assert.deepEqual(store.events, ["ensure", "read-secure", "read-legacy"]);
});

test("rejects malformed legacy sessions without deleting or replacing them", async () => {
  const store = persistence();
  store.state.legacy = "{bad json";
  await assert.rejects(loadOrMigrateLicensingSession(store.state), /session is unreadable/);
  assert.equal(store.state.legacy, "{bad json");
  assert.equal(store.events.includes("remove-legacy"), false);
});

test("retains the legacy recovery copy when decrypted secure data is invalid", async () => {
  const store = persistence();
  store.state.secure = "{malformed secure payload";
  store.state.legacy = valid;
  await assert.rejects(loadOrMigrateLicensingSession(store.state), /session is unreadable/);
  assert.equal(store.state.legacy, valid);
  assert.equal(store.events.includes("remove-legacy"), false);
});
