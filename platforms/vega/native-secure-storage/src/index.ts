import NativeVegaSecureStorage from "./turbo-modules/VegaSecureStorage";

export const VegaSecureStorage = {
  initialize(): Promise<string> {
    return NativeVegaSecureStorage.initialize();
  },
  encrypt(plaintext: string): Promise<string> {
    return NativeVegaSecureStorage.encrypt(plaintext);
  },
  decrypt(envelope: string): Promise<string> {
    return NativeVegaSecureStorage.decrypt(envelope);
  }
};
