# Security notes

## Sensitive data

- M3U URLs, Xtream host/user/password values, saved playlist records and the parental PIN are encrypted before being written to Preferences DataStore.
- Encryption uses AES-256-GCM with a non-exportable key stored in Android Keystore.
- Existing plaintext values are migrated on startup and their old DataStore keys are removed after encryption succeeds.
- If an encrypted value cannot be decrypted (for example, after app data is restored without its Keystore key), DRIFT cannot recover it; enter the source or PIN again.
- IPTV provider requests use a dedicated OkHttp client with disk caching disabled because M3U URLs and Xtream request URLs may contain credentials or signed tokens. The legacy HTTP cache directory from earlier versions is removed during initialization before a new cache for non-provider traffic is created.

## Network transport

Some IPTV providers only expose HTTP endpoints. DRIFT currently permits cleartext traffic to support those providers. HTTP does not protect credentials or streams in transit. Prefer HTTPS providers and trusted networks; do not use an untrusted public Wi-Fi connection for an HTTP provider.

The phone-to-TV setup form also uses HTTP on the local network. Its high-entropy, temporary QR token is intended to limit casual access, not to provide transport encryption. Use it only on a trusted local network and close the setup panel when finished.

## TMDB

The optional TMDB bearer token is supplied at build time and compiled into BuildConfig, which is packaged in the APK. It can be extracted from a distributed app. Do not put a privileged or private token in a client build. A production distribution should use a backend proxy or a token intended for public client use with appropriate restrictions and monitoring.

## Reporting

Do not publish provider credentials, playlist URLs, API tokens, signing keys or private user data in issues or pull requests. Rotate any credential that has been accidentally exposed.
