import type { KeplerTurboModule } from "@amazon-devices/keplerscript-turbomodule-api";
import { TurboModuleRegistry } from "@amazon-devices/keplerscript-turbomodule-api";

export interface DriftKeyVaultModule extends KeplerTurboModule {
  getSecurityLevel(): Promise<string>;
  encrypt(plaintextBase64: string): Promise<string>;
  decrypt(ivBase64: string, ciphertextBase64: string): Promise<string>;
  removeKey(): Promise<void>;
}

export default TurboModuleRegistry.getEnforcing<DriftKeyVaultModule>("DriftKeyVault");
