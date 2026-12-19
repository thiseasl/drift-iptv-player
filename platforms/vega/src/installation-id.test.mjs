import test from "node:test";
import assert from "node:assert/strict";
import { createInstallationId } from "./installation-id.ts";

test("creates a UUIDv4 installation identifier from secure random bytes", () => {
  let requestedLength = 0;
  const id = createInstallationId((length) => {
    requestedLength = length;
    return Uint8Array.from({ length }, (_, index) => index);
  });
  assert.equal(requestedLength, 16);
  assert.equal(id, "00010203-0405-4607-8809-0a0b0c0d0e0f");
});

test("rejects a broken random source instead of emitting a weak identifier", () => {
  assert.throws(() => createInstallationId(() => new Uint8Array(8)), /16 random bytes/);
});
