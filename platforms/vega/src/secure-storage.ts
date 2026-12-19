import AsyncStorage from "@amazon-devices/react-native-async-storage__async-storage";
import { VegaSecureStorage } from "@drift/vega-secure-storage";

let readiness: Promise<void> | null = null;

export async function ensureVegaSecureStorage(): Promise<void> {
  if (!readiness) {
    readiness = (async () => {
      const level = await VegaSecureStorage.initialize();
      if (level !== "TEE") {
        throw new Error("DRIFT requires a trusted-execution-environment keystore on this Fire TV device.");
      }
      // Prove both operations work before creating a new anonymous backend identity.
      const probe = await VegaSecureStorage.encrypt("DRIFT secure-storage readiness");
      const roundTrip = await VegaSecureStorage.decrypt(probe);
      if (roundTrip !== "DRIFT secure-storage readiness") {
        throw new Error("DRIFT secure-storage self-test failed.");
      }
      // Verify app-private persistence before creating an anonymous backend identity.
      const probeKey = "drift:secure-storage:readiness-probe";
      try {
        await AsyncStorage.setItem(probeKey, probe);
        if (await AsyncStorage.getItem(probeKey) !== probe) {
          throw new Error("DRIFT secure-storage persistence self-test failed.");
        }
      } finally {
        await AsyncStorage.removeItem(probeKey);
      }
    })();
  }
  try {
    await readiness;
  } catch (error) {
    readiness = null;
    throw new Error(
      "DRIFT could not access its TEE-backed licensing storage. Unlock the device and try again; do not reinstall the app.",
      { cause: error },
    );
  }
}

/** AsyncStorage stores ciphertext only; AES-GCM keys remain in the native keystore. */
export async function getSecureItem(key: string): Promise<string | null> {
  await ensureVegaSecureStorage();
  const envelope = await AsyncStorage.getItem(key);
  if (envelope === null) return null;
  if (!envelope.startsWith("v1:")) {
    throw new Error("The saved DRIFT secure-storage record has an unsupported format.");
  }
  try {
    return await VegaSecureStorage.decrypt(envelope);
  } catch (error) {
    throw new Error(
      "The saved DRIFT licensing session could not be authenticated or decrypted. Do not reinstall the app; contact DRIFT support.",
      { cause: error },
    );
  }
}

export async function setSecureItem(key: string, value: string): Promise<void> {
  await ensureVegaSecureStorage();
  const envelope = await VegaSecureStorage.encrypt(value);
  if (!envelope.startsWith("v1:")) {
    throw new Error("Vega secure storage returned an unsupported ciphertext format.");
  }
  await AsyncStorage.setItem(key, envelope);
}

export async function removeSecureItem(key: string): Promise<void> {
  await AsyncStorage.removeItem(key);
}
