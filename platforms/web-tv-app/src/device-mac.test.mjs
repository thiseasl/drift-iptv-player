import test from "node:test";
import assert from "node:assert/strict";
import { deriveAppMacFromDeviceId, isHardwareMac, normalizeMacAddress, persistAppMac } from "./device-mac.ts";

test("normalizeMacAddress accepts colon and plain hardware values", () => {
  assert.equal(normalizeMacAddress("aa-bb-cc-dd-ee-ff"), "AA:BB:CC:DD:EE:FF");
  assert.equal(normalizeMacAddress("AABBCCDDEEFF"), "AA:BB:CC:DD:EE:FF");
  assert.equal(normalizeMacAddress("00:00:00:00:00:00"), null);
  assert.equal(normalizeMacAddress("02:00:00:00:00:00"), null);
  assert.equal(normalizeMacAddress("01:00:00:00:00:01"), null);
  assert.equal(normalizeMacAddress("not-a-mac"), null);
});

test("isHardwareMac rejects locally administered and placeholder addresses", () => {
  assert.equal(isHardwareMac("00:11:22:33:44:55"), true);
  assert.equal(isHardwareMac("02:11:22:33:44:55"), false);
  assert.equal(isHardwareMac("02:00:00:00:00:00"), false);
});

test("deriveAppMacFromDeviceId is stable and locally administered", () => {
  const first = deriveAppMacFromDeviceId("DRIFT-DEVICE-1");
  const second = deriveAppMacFromDeviceId("DRIFT-DEVICE-1");
  assert.equal(first, second);
  assert.match(first, /^[0-9A-F]{2}(:[0-9A-F]{2}){5}$/);
  const firstOctet = Number.parseInt(first.slice(0, 2), 16);
  assert.equal(firstOctet & 0x01, 0);
  assert.equal(firstOctet & 0x02, 0x02);
  assert.notEqual(first, deriveAppMacFromDeviceId("DRIFT-DEVICE-2"));
});

test("persistAppMac reuses the stored value", () => {
  const store = new Map();
  const storage = {
    getItem: (key) => store.get(key) ?? null,
    setItem: (key, value) => { store.set(key, value); },
  };
  const first = persistAppMac("DEVICE-A", storage);
  const second = persistAppMac("DEVICE-B", storage);
  assert.equal(first, second);
});
