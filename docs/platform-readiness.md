# DRIFT platform readiness

**Review date:** 19 December 2026  
**Overall status:** Active development; no platform is release-certified.

## Current development state

### Android TV and Android phones/tablets
- Native Kotlin/Compose/Media3 app with separate TV and touch-first mobile product flavors.
- M3U/M3U8 URL and local-file imports, Xtream authentication, saved sources, profile-scoped favourites and Kids Mode, Live/Movies/Series catalogues, search/category filtering, XMLTV Now/Next, Continue Watching, and dedicated mobile playback controls.
- Recent merged work includes bounded playlist/XMLTV downloads, bounded playback retry policies, profile switching/creation fixes, series episode progress and Continue Watching, Kids Mode enforcement for already-open content, and profile-scoped recent searches on Android.
- Android CI exercises shared Kotlin tests, Android unit tests, debug APK assembly and emulator UI smoke tests. PR #176 adds UI regression coverage proving malformed M3U URLs and Xtream server URLs with embedded credentials are rejected before network access. PR #175 restores Skip Intro after seeking backwards. Both were merged on 16 December 2026 after the full Android CI workflow passed. Physical phone, tablet and TV validation is still required.

### iOS and iPadOS
- Native SwiftUI client with M3U/M3U8 and Xtream sources, Keychain-backed credentials, Live/Movies/Series catalogues, XMLTV Now/Next, profiles, favourites, Kids Mode, watch progress, Continue Watching, and AVPlayer controls.
- Recent merged work includes bounded playlist/XMLTV downloads, progress persistence on app backgrounding, profile-state isolation, series episode Continue Watching, Kids Mode enforcement against already-open content, and profile-scoped recent searches.
- XCTest and simulator CI are used for parser, persistence, profile, playback policy and source-setup coverage. Physical iPhone/iPad and representative provider testing remain release gates.

### macOS (Intel and Apple Silicon)
- Native SwiftUI desktop client supports remote and local M3U/M3U8 imports, Xtream Live TV/Movies/Series and episode loading, XMLTV Now/Next, search/category filtering, favourites, recently watched, Continue Watching and VOD resume.
- The playlist parser retains extended M3U metadata and accepts double-quoted, single-quoted and unquoted attributes; invalid/duplicate streams and oversized playlists are bounded/filtered.
- Provider source details, including Xtream credentials, are persisted through the macOS Keychain store. Local M3U imports retain a security-scoped bookmark and reload the selected file on launch; users can revoke the bookmark. The bookmark is saved only after a successful import. Users can create, rename, delete and switch between up to eight profile-scoped libraries (24-character names); Kids Mode hides provider-labelled adult content and stops an already-playing item when it is classified as adult. A 6–12 digit PIN stored in the macOS Keychain is required to disable Kids Mode. This remains a content-label filter rather than a full content-rating or provider-independent parental boundary. Bookmark relaunch, sandbox entitlement and PIN flows still require physical macOS validation.
- AVKit playback includes play/pause, 15-second seeking, live-channel navigation, episode navigation, audio/subtitle track menus, Fit/Fill aspect controls and up to three bounded retries for transient playback stalls/network failures.
- Kotlin Multiplatform is configured for `macosX64` (Intel) and `macosArm64` (Apple Silicon), with dedicated macOS CI compiling both shared targets and building the native app.
- Recent implementation commits add the eight-profile limit, Keychain-backed PIN protection for disabling Kids Mode, and security-scoped local-playlist bookmark persistence. The macOS CI workflows for these commits completed successfully. Remaining work includes richer player diagnostics, accessibility/localization, packaging/signing/notarization, and full Intel/Apple Silicon provider/device QA. CI does not validate sandbox bookmark relaunch, Keychain interaction on physical hardware, or real-provider playback.

### Fire TV Vega OS
- Separate React Native/Vega client; this is not the Android APK.
- M3U/Xtream Live, Movies and Series catalogues, category/search filtering, episode browsing, XMLTV Now/Next, source/profile-scoped favourites and recently watched history, and source/profile-scoped VOD/episode progress with Continue Watching are implemented. Main and Kids Mode profiles hide provider-labelled adult content in catalogues, episode lists and direct playback; this is not a PIN-protected parental boundary.
- Native direct-stream playback supports the platform's current URL-mode formats; play/pause, bounded seek controls and elapsed/duration display are implemented. Playback starts are cancelled safely when the player closes or the app is backgrounded.
- Persistent library data uses the Vega AsyncStorage integration. Provider credentials remain in memory only and are not persisted.
- **Merged:** PR #234 bounds Vega authentication, pairing and entitlement HTTP requests to 15 seconds, with regression tests for request/body timeouts and malformed/server-error responses. A failed refresh no longer silently deletes the anonymous session and creates a replacement identity that could orphan a permanently bound licence.
- **Merged:** PR #237 prevents stale Xtream series responses from overwriting a newly selected/closed series and enforces the 25 MB playlist limit using actual UTF-8 bytes. Vega type-check and all licensing, request-generation and playlist-size tests passed.
- The anonymous refresh token is still stored in unencrypted app-private AsyncStorage. This remains a production release blocker until an officially supported secure-storage mechanism is integrated and physically validated.
- **Merged:** PR #134 adds Xtream Movies and Series browsing; PR #194 adds XMLTV Now/Next; PR #196 adds source-scoped favourites, recent history and VOD/episode progress; PR #199 uses the current Vega 0.83 storage API and prevents stale playback starts; PR #200 adds transport controls. Vega TypeScript CI passed for these changes.
- **Merged:** PR #241 integrates Amazon's Vega-patched Shaka Player 4.16.13 for URL-detected HLS (`.m3u8`) and DASH (`.mpd`) manifests, retaining direct URL playback for progressive streams. The official Amazon package is downloaded and SHA-256 verified at build time; all 33 Amazon patches are applied to upstream Shaka v4.16.13. Vega CI passed the patched Shaka build, TypeScript checks and adaptive-manifest regression tests. This is build validation only: extensionless adaptive endpoints, real provider streams, MPEG-TS sequence behavior, audio/subtitle UX, recovery and long-session playback still require Vega Virtual Device or retail-device testing.
- **Secure-storage implementation path (19 December 2026):** Amazon's public Vega Native API 2.0 documents `IKeystoreModule.getMostSecurePrivateKeystore(credential)` for an app-principal-scoped keystore, `IKeystore.getSecurityLevel()` for checking the actual backend, `makeSymmetricKeyBuilder()` for key generation, and `getKey(name)` for reacquiring a persisted key handle. The symmetric builder requires a unique key name; exportability defaults to false and the key can be restricted to encryption/decryption purposes and AES-GCM block mode. The proposed native bridge must obtain the current app credential, request the most-secure private keystore, require and record the expected security level on retail hardware, create-or-retrieve a named non-exportable AES-GCM key, and expose only encrypt/decrypt operations to React Native—never raw key bytes. Amazon's API reference states most keystores persist keys automatically; the exact KeyVault implementation and privilege/service declarations must be verified against the installed Vega SDK 2.0 IDLs. The simulator's TEE label backed by SoftHSM is not evidence of physical hardware protection. Test process restart, app upgrade, locked/unavailable keystore, tampered ciphertext, uninstall/reinstall and retail-device security level before enabling it. Until that bridge is implemented and retail-validated, the existing AsyncStorage refresh-token storage remains a production blocker. GCM authentication failures currently surface as generic `SecurityError`; treat all such failures as secure-storage errors and never create a replacement anonymous identity.


### Browser-based TV, Samsung Tizen and LG webOS
- **Merged:** PR #124 integrates the Samsung Tizen AVPlay adapter, browser fallback, remote/media-key lifecycle, AVPlay error cleanup and shared TV-core regressions. Web TV app/core, Vega typecheck and Android CI passed before merge. Audio/subtitle selection, subtitle-off handling, Fit/Fill/Auto aspect controls, and buffering/completion status are implemented; Web TV App CI passed. Physical Tizen device validation and signed WGT packaging remain release gates.
- Shared TypeScript TV core and browser-runtime TV app support M3U/Xtream Live, Movies and Series catalogues, XMLTV Now/Next, search/category filtering, source/profile-scoped favourites and recently watched history, and source/profile-scoped Continue Watching/resume for VOD and episodes. Live TV is intentionally excluded from seek/resume progress.
- A browser-runtime profile selector and Kids Mode now separate favourites, recent history and resume state by profile, hiding provider-labelled adult content in catalogues, series episodes and direct playback.
- Playback start/stop races are guarded so late browser/native play promises cannot restart a closed player; unsupported resume seeking falls back to the beginning instead of failing playback.
- **Merged Tizen work:** PR #124 wires Samsung AVPlay with browser fallback, surfaces AVPlay errors, adds TV remote/media-key behavior and expands shared M3U/Xtream regressions. PRs #143/#144 add audio/subtitle track selection, subtitle-off handling and Fit/Fill/Auto aspect controls; PR #149 exposes buffering and completion status. Web TV App CI passed for these changes. Physical Tizen validation and signed WGT packaging remain release gates.
- LG webOS currently uses the browser HTML-video path and Back-key handling; audio/subtitle selection is available when the runtime exposes standard HTML media track APIs. A dedicated webOS lifecycle/media adapter, codec behavior and remote-control behavior still require SDK/emulator and physical-TV validation.
- Tizen WGT and webOS IPK packaging, signing and store certification are not complete.

### Hisense VIDAA, Whale TV and Titan OS
- Added separate hosted-HTML5 deployment targets under `platforms/vidaa`, `platforms/whale` and `platforms/titan`. They stage the shared browser TV client with M3U/M3U8 and Xtream Live/Movies/Series catalogues, XMLTV Now/Next, search/category filtering, favourites, recent history, Continue Watching and browser playback.
- Run `npm run stage:vidaa`, `npm run stage:whale` or `npm run stage:titan` from `platforms/web-tv-app`; `npm run stage:tv` stages all five HTML5 TV targets.
- These are hosted web-app deployment foundations, not native binaries or signed packages. VIDAA, Whale TV and Titan OS partner onboarding and hosted-store review remain required.
- Vendor-specific media APIs, remote key variants, device lifecycle, model/firmware compatibility, CORS/network behavior, physical-device QA and certification remain open. No undocumented vendor APIs are assumed.

### Roku
- BrightScript/SceneGraph client supports M3U and Xtream Live/Movies/Series catalogues, series episode retrieval, XMLTV Now/Next, search/category filtering, persistent favourites and recently watched history, encrypted single-source persistence, bounded playback retries and native Video playback.
- **Merged:** PR #183 adds source-scoped Recently Watched history; PR #191 adds source-scoped VOD/episode watch progress, ContentNode playStart resume and a Continue Watching filter. Roku SceneGraph CI passed for both. Physical feed-size, timezone, remote/focus and playback behavior still require Roku device testing. Multi-source management, profiles, parental controls, advanced player controls, audio/subtitle selection and certification remain outstanding.

### Other targets
- Windows has a native WinUI 3/WebView2 desktop shell with a staged WebView2 bundle, cross-architecture build metadata and Windows CI. Store/MSIX signing, bridge lifecycle/security regression coverage, physical hardware/codec QA, keyboard/controller validation and remaining desktop UX parity remain outstanding. Xtream credentials and licensing refresh sessions are stored in Windows Credential Manager; the browser runtime retains only a non-secret account locator.
- Apple tvOS has a native SwiftUI/AVPlayer client with HTTPS M3U/M3U8 loading, Xtream Live/Movies/Series and episode browsing, Keychain-backed source credentials, XMLTV Now/Next, search/category filtering, favourites, Recently Watched, Continue Watching/resume, and native audio/subtitle selection. Xtream EPG uses provider channel identifiers. Progress and history are device-wide rather than profile-scoped; profiles, Kids Mode, adaptive recovery and provider/device QA remain outstanding. A manual tvOS CI dispatch is available for platform-branch validation.
- VIDAA, Whale TV and Titan OS do not yet have native clients. Each requires platform-specific SDK access, implementation, device validation and distribution review.
- Android-based Fire TV may share the Android app where device/API compatibility permits; Vega OS requires its separate client.

### Commercial entitlement infrastructure
- Supabase schema and server-side device registration/revocation and entitlement snapshot functions are implemented. Entitlement resolution handles verified active, grace-period, billing-retry, expiry and revocation states; backend CI passed after the grace-period correction (PR #193).
- **Merged:** PR #236 gives website activation, checkout, pairing-status and billing-portal calls 15-second request/body timeouts, with regression tests for network stalls and invalid/server-error responses.
- Google Play Billing, Apple StoreKit purchases/restores, Amazon billing, storefront product configuration, receipt/token verification, webhook processing, trial eligibility, auth UX, licensing UI and production secret provisioning are not complete. Purchases must remain disabled until these are implemented and tested.

## Cross-platform engineering principles

- Keep playlist parsing, Xtream URL semantics and provider-independent rules covered by shared fixtures and regression tests.
- Keep credentials in platform-secure storage; do not persist provider secrets in plain text or logs.
- Bound remote playlist and XMLTV downloads, including responses without Content-Length.
- Treat successful CI builds as code validation only—not proof of codec compatibility, physical-device playback, accessibility, certification or store approval.
- Keep platform media engines and remote/focus behavior behind platform-specific adapters.

## Release gates

Before any platform is described as production-ready, complete:
1. Automated unit, integration and UI tests for critical source setup, catalogue, profile and playback journeys.
2. Physical-device validation across representative device generations, resolutions and provider stream formats.
3. Playback lifecycle, recovery, audio/subtitle selection, seeking/resume and long-session checks.
4. Accessibility, localization, privacy disclosures, permissions and secure-storage review.
5. Platform-specific signing, packaging, store metadata, certification and submission.

**Latest verified backend changes (19 December 2026):** PR #233 is merged. The Supabase billing-event migration preserves a yearly Premium entitlement through the already-paid `current_period_end` when a Stripe subscription is cancelled, and expires it only after that period ends. PR #238 is also merged and pins Supabase Backend CI to Deno v2.9.9. Both the PR validation and post-merge Supabase Backend CI passed database/RLS migration smoke tests, formatting, Edge Function type-check and entitlement-resolution tests.

**Merged mobile licensing hardening (PR #246):** Android device-registration/auth/pairing/entitlement calls use a dedicated no-cache OkHttp client with 15-second connect/read/write/call timeouts; iOS uses an ephemeral URLSession with 15-second request and 20-second resource timeouts. Both platforms preserve an existing anonymous identity when refresh fails or saved session data is unreadable. iOS Keychain reads distinguish a missing item from access failures, with regression tests added. Android unit/shared tests, debug APK assembly, Android mobile UI smoke tests, iOS Simulator build and XCTest all passed in the PR workflows. Physical-device network interruption and Keychain availability tests remain release gates.

**Vega installation identity hardening (PR #248, merged):** New installation-bound device IDs use Amazon Vega Crypto's asynchronous CSPRNG and UUIDv4 formatting; existing stored IDs are preserved. The first CI attempt exposed an incorrect assumption that Crypto.getRandom() was synchronous; the corrected implementation awaits the native API. The complete Vega CI workflow passed, including the Amazon Shaka build, TypeScript check and all regression suites. Amazon does not support this API in the Vega Virtual Device, so physical retail Fire TV Vega verification remains required.

Remaining work is implementation and validation: Android/iOS physical-device QA, mobile UI/accessibility and provider playback coverage, Android-based Fire TV compatibility, macOS Xtream/EPG and profile/player parity, Windows desktop feature parity and secure persistence, Tizen physical-device QA and signed WGT, webOS media/lifecycle adapter and signed IPK, Vega adaptive HLS/DASH device validation and secure source credential persistence, Roku multi-source management and player controls, tvOS profile/player parity, VIDAA/Whale/Titan native client feasibility and implementation, commercial end-to-end testing and production configuration, and platform certification. No platform is release-certified.
