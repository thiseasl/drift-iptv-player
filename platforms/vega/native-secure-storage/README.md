# DRIFT Vega secure storage native module

This package is the native boundary for Vega licensing-session encryption. It uses the Vega Native API 2.0 security, keystore and crypto IDLs. The key is generated in the app-principal-scoped keystore, is non-exportable, and is restricted to AES-GCM encrypt/decrypt. JavaScript receives only ciphertext envelopes; key bytes are never exposed.

The module deliberately requires a TEE security level. It does not silently fall back to a software keystore or AsyncStorage plaintext. The app manifest declares the keystore/security/crypto modules as optional so devices without the capability can still launch; licensing must fail closed on those devices.

Build with Vega SDK 2.0+ and Node.js 22.14+:

```sh
npm install
npm run build:js
npm run build:native:release
```

The native C++ implementation must be compiled against the exact SDK IDLs and validated on retail Fire TV Vega hardware before this package can be enabled in production. Vega Virtual Device success is not sufficient evidence of hardware-backed key protection.
