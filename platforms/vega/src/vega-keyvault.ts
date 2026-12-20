import { createKeplerCipher, readEncryptedSecret, type VegaSecretStore } from "./vega-secure-storage";

const KEYVAULT_PREFIX = "kv1:";
const WRAP_KEY_STORAGE = "drift:licensing:wrap-key:v1";

export type DriftKeyVault = {
  getSecurityLevel(): Promise<string>;
  encrypt(plaintextBase64: string): Promise<string>;
  decrypt(ivBase64: string, ciphertextBase64: string): Promise<string>;
  removeKey(): Promise<void>;
};

const UNAVAILABLE =
  "Vega KeyVault is unavailable or is not reporting TEE protection. DRIFT will not persist licensing secrets or provider passwords without the hardware KeyVault bridge.";

function bytesToBase64(bytes: Uint8Array): string {
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  let output = "";
  for (let index = 0; index < bytes.length; index += 3) {
    const first = bytes[index] ?? 0;
    const second = bytes[index + 1];
    const third = bytes[index + 2];
    const triple = (first << 16) | ((second ?? 0) << 8) | (third ?? 0);
    output += alphabet[(triple >> 18) & 63];
    output += alphabet[(triple >> 12) & 63];
    output += second === undefined ? "=" : alphabet[(triple >> 6) & 63];
    output += third === undefined ? "=" : alphabet[triple & 63];
  }
  return output;
}

function base64ToBytes(value: string): Uint8Array {
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  const cleaned = value.replace(/[^A-Za-z0-9+/=]/g, "");
  const bytes: number[] = [];
  for (let index = 0; index < cleaned.length; index += 4) {
    const first = alphabet.indexOf(cleaned[index] ?? "A");
    const second = alphabet.indexOf(cleaned[index + 1] ?? "A");
    const thirdChar = cleaned[index + 2] ?? "=";
    const fourthChar = cleaned[index + 3] ?? "=";
    const third = thirdChar === "=" ? 0 : alphabet.indexOf(thirdChar);
    const fourth = fourthChar === "=" ? 0 : alphabet.indexOf(fourthChar);
    const triple = (first << 18) | (second << 12) | (third << 6) | fourth;
    bytes.push((triple >> 16) & 255);
    if (thirdChar !== "=") bytes.push((triple >> 8) & 255);
    if (fourthChar !== "=") bytes.push(triple & 255);
  }
  return new Uint8Array(bytes);
}

function decodeUtf8(bytes: Uint8Array): string {
  return new TextDecoder().decode(bytes);
}

function encodeUtf8(value: string): Uint8Array {
  const encoded: number[] = [];
  for (const character of value) {
    const codePoint = character.codePointAt(0) ?? 0;
    if (codePoint < 0x80) encoded.push(codePoint);
    else if (codePoint < 0x800) encoded.push(0xc0 | (codePoint >> 6), 0x80 | (codePoint & 0x3f));
    else if (codePoint < 0x10000) {
      encoded.push(0xe0 | (codePoint >> 12), 0x80 | ((codePoint >> 6) & 0x3f), 0x80 | (codePoint & 0x3f));
    } else {
      encoded.push(
        0xf0 | (codePoint >> 18),
        0x80 | ((codePoint >> 12) & 0x3f),
        0x80 | ((codePoint >> 6) & 0x3f),
        0x80 | (codePoint & 0x3f),
      );
    }
  }
  return new Uint8Array(encoded);
}

async function loadNativeKeyVault(): Promise<DriftKeyVault> {
  try {
    const native = await import("./turbo-modules/NativeDriftKeyVault");
    return native.default;
  } catch {
    throw new Error(UNAVAILABLE);
  }
}

export async function requireTeeKeyVault(): Promise<DriftKeyVault> {
  const vault = await loadNativeKeyVault();
  const level = await vault.getSecurityLevel();
  if (level !== "TEE" && level !== "SECURITY_LEVEL_TEE") {
    throw new Error(UNAVAILABLE);
  }
  return vault;
}

async function migrateLegacyRecord(
  store: VegaSecretStore,
  key: string,
  stored: string,
): Promise<string | null> {
  if (!stored.startsWith("v1:")) return stored.startsWith(KEYVAULT_PREFIX) ? null : stored;
  const wrappingKey = await store.getItem(WRAP_KEY_STORAGE);
  if (!wrappingKey) {
    throw new Error("The saved DRIFT secret cannot be migrated because the previous wrapping key is missing.");
  }
  const plaintext = await readEncryptedSecret(store, await createKeplerCipher(), key);
  if (plaintext === null) return null;
  await writeProtectedSecret(store, key, plaintext);
  await store.removeItem(WRAP_KEY_STORAGE);
  return plaintext;
}

export async function writeProtectedSecret(store: VegaSecretStore, key: string, value: string): Promise<void> {
  const vault = await requireTeeKeyVault();
  const encrypted = JSON.parse(await vault.encrypt(bytesToBase64(encodeUtf8(value)))) as { iv?: string; ciphertext?: string };
  if (!encrypted.iv || !encrypted.ciphertext) {
    throw new Error(UNAVAILABLE);
  }
  await store.setItem(key, `${KEYVAULT_PREFIX}${encrypted.iv}:${encrypted.ciphertext}`);
}

export async function readProtectedSecret(store: VegaSecretStore, key: string): Promise<string | null> {
  const stored = await store.getItem(key);
  if (stored === null) return null;
  if (!stored.startsWith(KEYVAULT_PREFIX)) {
    return migrateLegacyRecord(store, key, stored);
  }
  const parts = stored.split(":");
  if (parts.length !== 3 || !parts[1] || !parts[2]) {
    throw new Error("The saved DRIFT secret is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.");
  }
  try {
    const vault = await requireTeeKeyVault();
    return decodeUtf8(base64ToBytes(await vault.decrypt(parts[1], parts[2])));
  } catch {
    throw new Error("The saved DRIFT secret is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.");
  }
}

export async function removeProtectedSecret(store: VegaSecretStore, key: string): Promise<void> {
  await store.removeItem(key);
}
