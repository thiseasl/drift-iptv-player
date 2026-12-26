import assert from "node:assert/strict";
import test from "node:test";
import { entitlementRequiresActivation, playbackAllowed } from "../entitlement-gate.js";

test("unconfigured licensing keeps local playback", () => {
  assert.equal(playbackAllowed({
    licensingConfigured: false,
    entitlement: { active: false, expiresAt: "2020-01-01T00:00:00Z" },
  }), true);
});

test("expired trial blocks playback and asks for activation", () => {
  const options = {
    licensingConfigured: true,
    entitlement: { active: true, type: "FREE_TRIAL", expiresAt: "2026-01-01T00:00:00Z" },
    nowMs: Date.parse("2026-01-02T00:00:00Z"),
  };
  assert.equal(playbackAllowed(options), false);
  assert.equal(entitlementRequiresActivation(options), true);
});

test("missing snapshot allows playback until a check succeeds", () => {
  assert.equal(playbackAllowed({ licensingConfigured: true, entitlement: null }), true);
});
