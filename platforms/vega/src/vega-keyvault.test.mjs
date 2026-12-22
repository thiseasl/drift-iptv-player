import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const source = readFileSync(join(root, "src/vega-keyvault.ts"), "utf8");
const specHeader = readFileSync(join(root, "kepler/turbo-modules/generated/DriftKeyVaultSpec.h"), "utf8");
const specSource = readFileSync(join(root, "kepler/turbo-modules/generated/DriftKeyVaultSpec.cpp"), "utf8");
const cmake = readFileSync(join(root, "CMakeLists.txt"), "utf8");

test("Vega KeyVault persistence fails closed without TEE protection", () => {
  assert.match(source, /level !== "TEE"/);
  assert.match(source, /will not persist licensing secrets/);
  assert.doesNotMatch(source, /setItem\(WRAP_KEY_STORAGE/);
  assert.match(source, /KEYVAULT_PREFIX/);
});

test("Vega KeyVault native build includes generated TurboModule specs", () => {
  assert.match(specHeader, /class DriftKeyVaultSpec/);
  assert.match(specSource, /addMethod\("getSecurityLevel"/);
  assert.match(specSource, /addMethod\("encrypt"/);
  assert.match(specSource, /addMethod\("decrypt"/);
  assert.match(specSource, /addMethod\("removeKey"/);
  assert.match(cmake, /generated\/DriftKeyVaultSpec\.h/);
  assert.match(cmake, /generated\/DriftKeyVaultSpec\.cpp/);
});
