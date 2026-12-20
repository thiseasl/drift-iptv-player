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
  const ciphertext = await cipher.encrypt(new TextEncoder().encode(value), wrappingKey, iv);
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
    return new TextDecoder().decode(plaintext);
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
      const key = await keyBuilder.buildFromRaw(keyBytes.buffer.slice(keyBytes.byteOffset, keyBytes.byteOffset + keyBytes.byteLength));
      const builder = crypto.makeGcmCipherContextBuilder(crypto.getSymmetricAlgorithmByName(SymmetricAlgorithm.AES256));
      builder.key = key;
      builder.iv = iv.buffer.slice(iv.byteOffset, iv.byteOffset + iv.byteLength);
      const encrypted = await builder.buildEncryptionContext().encrypt(
        plaintext.buffer.slice(plaintext.byteOffset, plaintext.byteOffset + plaintext.byteLength),
      );
      return new Uint8Array(encrypted);
    },
    async decrypt(ciphertext: Uint8Array, keyBytes: Uint8Array, iv: Uint8Array): Promise<Uint8Array> {
      const keyBuilder = crypto.makeSymmetricKeyBuilder();
      keyBuilder.exportable = true;
      keyBuilder.purposes = [KeyPurpose.ENCRYPT, KeyPurpose.DECRYPT];
      const key = await keyBuilder.buildFromRaw(keyBytes.buffer.slice(keyBytes.byteOffset, keyBytes.byteOffset + keyBytes.byteLength));
      const builder = crypto.makeGcmCipherContextBuilder(crypto.getSymmetricAlgorithmByName(SymmetricAlgorithm.AES256));
      builder.key = key;
      builder.iv = iv.buffer.slice(iv.byteOffset, iv.byteOffset + iv.byteLength);
      const decrypted = await builder.buildDecryptionContext().decrypt(
        ciphertext.buffer.slice(ciphertext.byteOffset, ciphertext.byteOffset + ciphertext.byteLength),
      );
      return new Uint8Array(decrypted);
    },
  };
}
