import assert from "node:assert/strict";
import test from "node:test";
import { createEncryptedLocalLicensingStorage } from "./encrypted-local-storage.ts";

function memoryStorage() {
  const data = new Map();
  return {
    getItem(key) { return data.has(key) ? data.get(key) : null; },
    setItem(key, value) { data.set(key, String(value)); },
    removeItem(key) { data.delete(key); },
    data,
  };
}

test("TV licensing sessions are stored as authenticated ciphertext", async () => {
  const storage = memoryStorage();
  const vault = createEncryptedLocalLicensingStorage(storage);
  await vault.setItem("drift.auth.session.v1", "{\"refresh_token\":\"abc\"}");
  const stored = storage.getItem("drift.auth.session.v1");
  assert.equal(stored?.startsWith("v1:"), true);
  assert.equal(stored?.includes("refresh_token"), false);
  assert.equal(await vault.getItem("drift.auth.session.v1"), "{\"refresh_token\":\"abc\"}");
});

test("legacy plaintext TV sessions migrate to ciphertext", async () => {
  const storage = memoryStorage();
  storage.setItem("drift.auth.session.v1", "{\"refresh_token\":\"legacy\"}");
  const vault = createEncryptedLocalLicensingStorage(storage);
  assert.equal(await vault.getItem("drift.auth.session.v1"), "{\"refresh_token\":\"legacy\"}");
  assert.equal(storage.getItem("drift.auth.session.v1")?.startsWith("v1:"), true);
});
