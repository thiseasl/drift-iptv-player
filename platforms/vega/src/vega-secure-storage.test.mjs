import assert from "node:assert/strict";
import test from "node:test";
import { webcrypto } from "node:crypto";
import { readEncryptedSecret, writeEncryptedSecret } from "./vega-secure-storage.ts";

function memoryStore() {
  const data = new Map();
  return {
    async getItem(key) { return data.has(key) ? data.get(key) : null; },
    async setItem(key, value) { data.set(key, value); },
    async removeItem(key) { data.delete(key); },
    data,
  };
}

const cipher = {
  async randomBytes(length) {
    return webcrypto.getRandomValues(new Uint8Array(length));
  },
  async encrypt(plaintext, key, iv) {
    const cryptoKey = await webcrypto.subtle.importKey("raw", key, "AES-GCM", false, ["encrypt"]);
    return new Uint8Array(await webcrypto.subtle.encrypt({ name: "AES-GCM", iv }, cryptoKey, plaintext));
  },
  async decrypt(ciphertext, key, iv) {
    const cryptoKey = await webcrypto.subtle.importKey("raw", key, "AES-GCM", false, ["decrypt"]);
    return new Uint8Array(await webcrypto.subtle.decrypt({ name: "AES-GCM", iv }, cryptoKey, ciphertext));
  },
};

test("Vega licensing secrets are stored as authenticated ciphertext", async () => {
  const store = memoryStore();
  await writeEncryptedSecret(store, cipher, "drift:licensing:session:v1", "{\"refresh_token\":\"abc\"}");
  const stored = await store.getItem("drift:licensing:session:v1");
  assert.equal(stored?.startsWith("v1:"), true);
  assert.equal(stored?.includes("refresh_token"), false);
  assert.equal(await readEncryptedSecret(store, cipher, "drift:licensing:session:v1"), "{\"refresh_token\":\"abc\"}");
});

test("legacy plaintext Vega sessions remain readable for migration", async () => {
  const store = memoryStore();
  await store.setItem("drift:licensing:session:v1", "{\"refresh_token\":\"legacy\"}");
  assert.equal(await readEncryptedSecret(store, cipher, "drift:licensing:session:v1"), "{\"refresh_token\":\"legacy\"}");
});

test("tampered Vega ciphertext does not create a replacement identity", async () => {
  const store = memoryStore();
  await writeEncryptedSecret(store, cipher, "drift:licensing:session:v1", "{\"refresh_token\":\"abc\"}");
  await store.setItem("drift:licensing:session:v1", "v1:AAAA:BBBB");
  await assert.rejects(
    () => readEncryptedSecret(store, cipher, "drift:licensing:session:v1"),
    /unreadable/,
  );
});
