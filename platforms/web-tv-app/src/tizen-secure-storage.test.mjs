import assert from "node:assert/strict";
import test from "node:test";
import { createTizenLicensingStorage, readTizenSecret, writeTizenSecret } from "./tizen-secure-storage.ts";

function fakeKeyManager() {
  const store = new Map();
  return {
    store,
    saveData(name, rawData, _password, success) {
      store.set(name, rawData);
      success?.();
    },
    getData(alias) {
      const name = typeof alias === "string" ? alias : alias.name;
      if (!store.has(name)) throw new Error("missing");
      return store.get(name);
    },
    removeData(alias) {
      const name = typeof alias === "string" ? alias : alias.name;
      store.delete(name);
    },
    getDataAliasList() {
      return [...store.keys()].map((name) => ({ name }));
    },
  };
}

test("Tizen licensing storage writes secrets to Key Manager and migrates localStorage", async () => {
  const manager = fakeKeyManager();
  const fallback = {
    data: new Map([["drift.auth.session.v1", "legacy-session"]]),
    getItem(key) { return this.data.get(key) ?? null; },
    setItem(key, value) { this.data.set(key, value); },
    removeItem(key) { this.data.delete(key); },
  };
  const storage = createTizenLicensingStorage({ tizen: { keymanager: manager } }, fallback);
  assert.equal(await storage.getItem("drift.auth.session.v1"), "legacy-session");
  assert.equal(await readTizenSecret("drift.auth.session.v1", { tizen: { keymanager: manager } }), "legacy-session");
  assert.equal(fallback.getItem("drift.auth.session.v1"), null);
  await storage.setItem("drift.auth.session.v1", "next-session");
  assert.equal(manager.store.get("drift.auth.session.v1"), "next-session");
  await writeTizenSecret("xtream.home", "secret", { tizen: { keymanager: manager } });
  assert.equal(await readTizenSecret("xtream.home", { tizen: { keymanager: manager } }), "secret");
});
