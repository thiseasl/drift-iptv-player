import type { DriftLicensingStorage } from "../../web-tv-core/src/licensing.js";
import { UI_LANGUAGE_STORAGE_KEY, normalizeUiLanguage, uiText } from "../../web-tv-core/dist/ui-language.js";

function storageLanguage(storage: Storage): string {
  try {
    return normalizeUiLanguage(storage.getItem(UI_LANGUAGE_STORAGE_KEY));
  } catch {
    return "en";
  }
}

const KEY_STORAGE = "drift.licensing.wrap-key.v1";
const RECORD_PREFIX = "v1:";

function bytesToBase64(bytes: Uint8Array): string {
  let binary = "";
  for (const value of bytes) binary += String.fromCharCode(value);
  return btoa(binary);
}

function base64ToBytes(value: string): Uint8Array {
  const binary = atob(value);
  const bytes = new Uint8Array(binary.length);
  for (let index = 0; index < binary.length; index += 1) bytes[index] = binary.charCodeAt(index);
  return bytes;
}

async function wrappingKey(storage: Storage): Promise<CryptoKey> {
  const existing = storage.getItem(KEY_STORAGE);
  if (existing) {
    return crypto.subtle.importKey("raw", base64ToBytes(existing), "AES-GCM", false, ["encrypt", "decrypt"]);
  }
  const raw = crypto.getRandomValues(new Uint8Array(32));
  storage.setItem(KEY_STORAGE, bytesToBase64(raw));
  return crypto.subtle.importKey("raw", raw, "AES-GCM", false, ["encrypt", "decrypt"]);
}

export async function writeEncryptedLocalSecret(storage: Storage, key: string, value: string): Promise<void> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const cipherKey = await wrappingKey(storage);
  const ciphertext = new Uint8Array(await crypto.subtle.encrypt(
    { name: "AES-GCM", iv },
    cipherKey,
    new TextEncoder().encode(value),
  ));
  storage.setItem(key, `${RECORD_PREFIX}${bytesToBase64(iv)}:${bytesToBase64(ciphertext)}`);
}

export async function readEncryptedLocalSecret(storage: Storage, key: string): Promise<string | null> {
  const stored = storage.getItem(key);
  if (stored === null) return null;
  if (!stored.startsWith(RECORD_PREFIX)) return stored;
  const parts = stored.split(":");
  if (parts.length !== 3 || !parts[1] || !parts[2]) {
    throw new Error(uiText(storageLanguage(storage), "sessionUnreadable"));
  }
  try {
    const cipherKey = await wrappingKey(storage);
    const plaintext = await crypto.subtle.decrypt(
      { name: "AES-GCM", iv: base64ToBytes(parts[1]) },
      cipherKey,
      base64ToBytes(parts[2]),
    );
    return new TextDecoder().decode(plaintext);
  } catch {
    throw new Error(uiText(storageLanguage(storage), "sessionUnreadable"));
  }
}

export function createEncryptedLocalLicensingStorage(storage: Storage = localStorage): DriftLicensingStorage {
  return {
    async getItem(key: string): Promise<string | null> {
      const value = await readEncryptedLocalSecret(storage, key);
      if (value !== null && !storage.getItem(key)?.startsWith(RECORD_PREFIX)) {
        await writeEncryptedLocalSecret(storage, key, value);
      }
      return value;
    },
    async setItem(key: string, value: string): Promise<void> {
      if (!value) {
        storage.removeItem(key);
        return;
      }
      await writeEncryptedLocalSecret(storage, key, value);
    },
  };
}
