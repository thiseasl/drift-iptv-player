const assert = require("node:assert/strict");
const test = require("node:test");
const identity = require("./device-identity.js");

test("accepts a real unicast MAC and normalizes separators", () => {
  assert.equal(identity.normalizeMac("a0-b2-c3-d4-e5-f6"), "A0:B2:C3:D4:E5:F6");
  assert.equal(identity.isRealMac("A0B2C3D4E5F6"), true);
});

test("rejects generated-looking placeholders and never treats them as real", () => {
  assert.equal(identity.isPlaceholderMac("02:00:00:00:00:00"), true);
  assert.equal(identity.isRealMac("02:00:00:00:00:00"), false);
  assert.equal(identity.isRealMac("00:00:00:00:00:00"), false);
  assert.equal(identity.isRealMac("FF:FF:FF:FF:FF:FF"), false);
  assert.match(identity.macError("02:00:00:00:00:00"), /placeholder/);
});

test("accepts a stable app MAC used when the hardware MAC is hidden", () => {
  assert.equal(identity.isRealMac("02:11:22:33:44:55"), true);
  assert.equal(identity.normalizeMac("02-11-22-33-44-55"), "02:11:22:33:44:55");
  assert.equal(identity.macError("02:11:22:33:44:55"), "");
});

test("keeps Device ID validation separate from MAC validation", () => {
  assert.equal(identity.isDeviceId("DRFT-ABCD-1234-ABCD-1234-ABCD-1234"), true);
  assert.equal(identity.isDeviceId("A1:B2:C3:D4:E5:F6"), false);
});
