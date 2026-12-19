import type { KeplerTurboModule } from "@amazon-devices/keplerscript-turbomodule-api";
import { TurboModuleRegistry } from "@amazon-devices/keplerscript-turbomodule-api";

/**
 * Native-only storage backed by an app-principal-scoped Vega keystore.
 * The native implementation never exports key material to JavaScript.
 */
export interface VegaSecureStorage extends KeplerTurboModule {
  /** Creates or opens the non-exportable key and requires a TEE keystore. */
  initialize(): Promise<string>;
  /** AES-256-GCM encrypts UTF-8 data and returns a versioned IV+ciphertext envelope. */
  encrypt(plaintext: string): Promise<string>;
  /** Authenticates and decrypts a versioned AES-256-GCM envelope. */
  decrypt(envelope: string): Promise<string>;
}

export default TurboModuleRegistry.getEnforcing<VegaSecureStorage>("VegaSecureStorage");
