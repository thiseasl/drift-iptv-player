export type LicensingSession = {
  access_token: string;
  refresh_token: string;
  expires_at?: number;
};

export interface LicensingSessionPersistence {
  ensureSecureStorage(): Promise<void>;
  readSecureSession(): Promise<string | null>;
  writeSecureSession(value: string): Promise<void>;
  readLegacySession(): Promise<string | null>;
  removeLegacySession(): Promise<void>;
}

export function parseLicensingSession(serialized: string): LicensingSession {
  let parsed: LicensingSession;
  try {
    parsed = JSON.parse(serialized) as LicensingSession;
  } catch {
    throw new Error(
      "The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.",
    );
  }
  if (!parsed || typeof parsed.refresh_token !== "string" || !parsed.refresh_token) {
    throw new Error(
      "The saved DRIFT licensing session is incomplete. Do not reinstall the app; contact DRIFT support to protect your device licence.",
    );
  }
  return parsed;
}

/**
 * Loads the encrypted session or migrates the old plaintext record.
 * The legacy value is deleted only after encrypted persistence succeeds.
 * A corrupt encrypted record never falls back to plaintext or a new identity.
 */
export async function loadOrMigrateLicensingSession(
  persistence: LicensingSessionPersistence,
): Promise<LicensingSession | null> {
  await persistence.ensureSecureStorage();
  const saved = await persistence.readSecureSession();
  const legacy = await persistence.readLegacySession();

  if (saved !== null) {
    // Validate the decrypted session before deleting the recovery copy. A
    // ciphertext can authenticate successfully yet contain invalid session
    // JSON (for example after a buggy older client wrote the wrong payload).
    const session = parseLicensingSession(saved);
    if (legacy !== null) {
      await persistence.removeLegacySession();
    }
    return session;
  }

  if (legacy === null) return null;

  const previous = parseLicensingSession(legacy);
  const encryptedValue = JSON.stringify(previous);
  await persistence.writeSecureSession(encryptedValue);
  // Keep the plaintext recovery copy until secure persistence has succeeded.
  await persistence.removeLegacySession();
  return previous;
}
