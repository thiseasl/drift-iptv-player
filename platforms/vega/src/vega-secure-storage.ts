export interface VegaSecretStore {
  getItem(key: string): Promise<string | null>;
  setItem(key: string, value: string): Promise<void>;
  removeItem(key: string): Promise<void>;
}

export interface VegaCipher {
  randomBytes(length: number): Promise<Uint8Array>;
  encrypt(plaintext: Uint8Array, key: Uint8Array, iv: Uint8Array): Promise<Uint8Array>;
  decrypt(ciphertext: Uint8Array, key: Uint8Array, iv: Uint8Array): Promise<Uint8Array>;
}

const KEY_STORAGE = "drift:licensing:wrap-key:v1";
const RECORD_PREFIX = "v1:";

const BASE64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

function bytesToBase64(bytes: Uint8Array): string {
  let output = "";
  for (let index = 0; index < bytes.length; index += 3) {
    const first = bytes[index] ?? 0;
    const second = bytes[index + 1];
    const third = bytes[index + 2];
    const triple = (first << 16) | ((second ?? 0) << 8) | (third ?? 0);
    output += BASE64_ALPHABET[(triple >> 18) & 63];
    output += BASE64_ALPHABET[(triple >> 12) & 63];
    output += second === undefined ? "=" : BASE64_ALPHABET[(triple >> 6) & 63];
    output += third === undefined ? "=" : BASE64_ALPHABET[triple & 63];
  }
  return output;
}

function base64ToBytes(value: string): Uint8Array {
  const cleaned = value.replace(/[^A-Za-z0-9+/=]/g, "");
  const bytes: number[] = [];
  for (let index = 0; index < cleaned.length; index += 4) {
    const first = BASE64_ALPHABET.indexOf(cleaned[index] ?? "A");
    const second = BASE64_ALPHABET.indexOf(cleaned[index + 1] ?? "A");
    const thirdChar = cleaned[index + 2] ?? "=";
    const fourthChar = cleaned[index + 3] ?? "=";
    const third = thirdChar === "=" ? 0 : BASE64_ALPHABET.indexOf(thirdChar);
    const fourth = fourthChar === "=" ? 0 : BASE64_ALPHABET.indexOf(fourthChar);
    const triple = (first << 18) | (second << 12) | (third << 6) | fourth;
    bytes.push((triple >> 16) & 255);
    if (thirdChar !== "=") bytes.push((triple >> 8) & 255);
    if (fourthChar !== "=") bytes.push(triple & 255);
  }
  return new Uint8Array(bytes);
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

function decodeUtf8(bytes: Uint8Array): string {
  let output = "";
  for (let index = 0; index < bytes.length; ) {
    const first = bytes[index] ?? 0;
    if (first < 0x80) {
      output += String.fromCharCode(first);
      index += 1;
    } else if (first < 0xe0) {
      output += String.fromCharCode(((first & 0x1f) << 6) | ((bytes[index + 1] ?? 0) & 0x3f));
      index += 2;
    } else if (first < 0xf0) {
      output += String.fromCharCode(((first & 0x0f) << 12) | (((bytes[index + 1] ?? 0) & 0x3f) << 6) | ((bytes[index + 2] ?? 0) & 0x3f));
      index += 3;
    } else {
      const codePoint = ((first & 0x07) << 18)
        | (((bytes[index + 1] ?? 0) & 0x3f) << 12)
        | (((bytes[index + 2] ?? 0) & 0x3f) << 6)
        | ((bytes[index + 3] ?? 0) & 0x3f);
      output += String.fromCodePoint(codePoint);
      index += 4;
    }
  }
  return output;
}

function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  return copy.buffer;
}

async function loadOrCreateKey(store: VegaSecretStore, cipher: VegaCipher): Promise<Uint8Array> {
  const existing = await store.getItem(KEY_STORAGE);
  if (existing) return base64ToBytes(existing);
  const key = await cipher.randomBytes(32);
  await store.setItem(KEY_STORAGE, bytesToBase64(key));
  return key;
}

export async function writeEncryptedSecret(
  store: VegaSecretStore,
  cipher: VegaCipher,
  key: string,
  value: string,
): Promise<void> {
  const wrappingKey = await loadOrCreateKey(store, cipher);
  const iv = await cipher.randomBytes(12);
  const ciphertext = await cipher.encrypt(encodeUtf8(value), wrappingKey, iv);
  await store.setItem(key, `${RECORD_PREFIX}${bytesToBase64(iv)}:${bytesToBase64(ciphertext)}`);
}

export async function readEncryptedSecret(
  store: VegaSecretStore,
  cipher: VegaCipher,
  key: string,
): Promise<string | null> {
  const stored = await store.getItem(key);
  if (stored === null) return null;
  if (!stored.startsWith(RECORD_PREFIX)) return stored;
  const parts = stored.split(":");
  if (parts.length !== 3 || !parts[1] || !parts[2]) {
    throw new Error("The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.");
  }
  try {
    const wrappingKey = await loadOrCreateKey(store, cipher);
    const plaintext = await cipher.decrypt(base64ToBytes(parts[2]), wrappingKey, base64ToBytes(parts[1]));
    return decodeUtf8(plaintext);
  } catch {
    throw new Error("The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.");
  }
}

export async function createKeplerCipher(): Promise<VegaCipher> {
  const { Crypto, KeyPurpose, SymmetricAlgorithm } = await import("@amazon-devices/keplercrypto");
  const crypto = new Crypto();
  return {
    async randomBytes(length: number): Promise<Uint8Array> {
      return new Uint8Array(await crypto.getRandom(length));
    },
    async encrypt(plaintext: Uint8Array, keyBytes: Uint8Array, iv: Uint8Array): Promise<Uint8Array> {
      const keyBuilder = crypto.makeSymmetricKeyBuilder();
      keyBuilder.exportable = true;
      keyBuilder.purposes = [KeyPurpose.ENCRYPT, KeyPurpose.DECRYPT];
      const key = await keyBuilder.buildFromRaw(toArrayBuffer(keyBytes));
      const builder = crypto.makeGcmCipherContextBuilder(crypto.getSymmetricAlgorithmByName(SymmetricAlgorithm.AES256));
      builder.key = key;
      builder.iv = toArrayBuffer(iv);
      const encrypted = await builder.buildEncryptionContext().encrypt(toArrayBuffer(plaintext));
      return new Uint8Array(encrypted);
    },
    async decrypt(ciphertext: Uint8Array, keyBytes: Uint8Array, iv: Uint8Array): Promise<Uint8Array> {
      const keyBuilder = crypto.makeSymmetricKeyBuilder();
      keyBuilder.exportable = true;
      keyBuilder.purposes = [KeyPurpose.ENCRYPT, KeyPurpose.DECRYPT];
      const key = await keyBuilder.buildFromRaw(toArrayBuffer(keyBytes));
      const builder = crypto.makeGcmCipherContextBuilder(crypto.getSymmetricAlgorithmByName(SymmetricAlgorithm.AES256));
      builder.key = key;
      builder.iv = toArrayBuffer(iv);
      const decrypted = await builder.buildDecryptionContext().decrypt(toArrayBuffer(ciphertext));
      return new Uint8Array(decrypted);
    },
  };
}
