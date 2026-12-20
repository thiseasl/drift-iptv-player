import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const source = readFileSync(join(dirname(fileURLToPath(import.meta.url)), "vega-keyvault.ts"), "utf8");

test("Vega KeyVault persistence fails closed without TEE protection", () => {
  assert.match(source, /level !== "TEE"/);
  assert.match(source, /will not persist licensing secrets/);
  assert.doesNotMatch(source, /setItem\(WRAP_KEY_STORAGE/);
  assert.match(source, /KEYVAULT_PREFIX/);
});
