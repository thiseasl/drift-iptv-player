# DRIFT platform readiness

**Review date:** 22 December 2026  
**Overall status:** Installed-app development is implemented across the native and packaged TV targets; no platform is release-certified. Physical-device QA, store signing, production secrets and legal identity remain outstanding.

## Current development state

### Android TV and Android phones/tablets
- Native Kotlin/Compose/Media3 app with TV, mobile and Amazon Fire TV Android product flavors. The Fire TV flavor uses the leanback UI and is distinct from the Vega OS client.
- M3U/M3U8 URL and local-file imports, Xtream authentication, up to eight saved sources, profile-scoped favourites and Kids Mode, Live/Movies/Series catalogues, search/category filtering, XMLTV Now/Next, Continue Watching, and dedicated mobile playback controls.
- Kids Mode PINs are stored as salted SHA-256 hashes. Existing encrypted PINs remain verifiable and are migrated to a hash after a successful check. Android phones and tablets require the PIN to leave a Kids profile, disable Kids Mode, or delete a Kids profile.
- Recent merged work includes bounded playlist/XMLTV downloads, bounded playback retry policies, profile switching/creation fixes, series episode progress and Continue Watching, Kids Mode enforcement for already-open content, and profile-scoped recent searches on Android.
- Android CI exercises shared Kotlin tests, Android unit tests, debug APK assembly and emulator UI smoke tests. PR #176 adds UI regression coverage proving malformed M3U URLs and Xtream server URLs with embedded credentials are rejected before network access. PR #175 restores Skip Intro after seeking backwards. Both were merged on 16 December 2026 after the full Android CI workflow passed. Physical phone, tablet and TV validation is still required.

### iOS and iPadOS
- Native SwiftUI client with M3U/M3U8 and Xtream sources, up to eight saved playlists, Keychain-backed credentials, Live/Movies/Series catalogues, XMLTV Now/Next, profiles, favourites, Kids Mode, watch progress, Continue Watching, AVPlayer controls and Picture in Picture where supported. A salted Keychain PIN is required to disable Kids Mode or leave a Kids Mode profile. Kids Mode remains a provider-label filter rather than a ratings authority.
- Recent merged work includes bounded playlist/XMLTV downloads, progress persistence on app backgrounding, profile-state isolation, series episode Continue Watching, Kids Mode enforcement against already-open content, and profile-scoped recent searches.
- XCTest and simulator CI are used for parser, persistence, profile, playback policy and source-setup coverage. Physical iPhone/iPad and representative provider testing remain release gates.

### macOS (Intel and Apple Silicon)
- Native SwiftUI desktop client supports remote and local M3U/M3U8 imports, Xtream Live TV/Movies/Series and episode loading, XMLTV Now/Next, search/category filtering, favourites, recently watched, Continue Watching and VOD resume.
- The playlist parser retains extended M3U metadata and accepts double-quoted, single-quoted and unquoted attributes; invalid/duplicate streams and oversized playlists are bounded/filtered.
- Provider source details, including Xtream credentials, are persisted through the macOS Keychain store. The client can keep up to eight named saved sources and switch among them. Local M3U imports retain a security-scoped bookmark and reload the selected file on launch; users can revoke the bookmark. The bookmark is saved only after a successful import. Users can create, rename, delete and switch between up to eight profile-scoped libraries (24-character names); Kids Mode hides provider-labelled adult content and stops an already-playing item when it is classified as adult. A 6–12 digit PIN stored in the macOS Keychain is required to disable Kids Mode. This remains a content-label filter rather than a full content-rating or provider-independent parental boundary. Bookmark relaunch, sandbox entitlement and PIN flows still require physical macOS validation.
- AVKit playback includes play/pause, 15-second seeking, live-channel navigation, episode navigation, audio/subtitle track menus, Fit/Fill aspect controls, fullscreen and up to three bounded retries for transient playback stalls/network failures. The Kids Mode PIN is stored as a Keychain hash.
- Kotlin Multiplatform is configured for `macosX64` (Intel) and `macosArm64` (Apple Silicon), with dedicated macOS CI compiling both shared targets and building the native app.
- Recent implementation commits add the eight-profile limit, Keychain-backed PIN protection for disabling Kids Mode, and security-scoped local-playlist bookmark persistence. The macOS CI workflows for these commits completed successfully. Remaining work includes richer player diagnostics, packaging/signing/notarization, and full Intel/Apple Silicon provider/device QA. CI does not validate sandbox bookmark relaunch, Keychain interaction on physical hardware, or real-provider playback.

### Fire TV Vega OS
- Separate React Native/Vega client; this is not the Android APK.
- M3U/Xtream Live, Movies and Series catalogues, category/search filtering, episode browsing, XMLTV Now/Next, source/profile-scoped favourites and recently watched history, and source/profile-scoped VOD/episode progress with Continue Watching are implemented. Main and Kids Mode profiles hide provider-labelled adult content in catalogues, episode lists and direct playback. Leaving Kids Mode requires a 6–12 digit PIN stored as a salted hash in app-private storage. This remains a label filter, not a ratings authority.
- Native direct-stream playback supports the platform's current URL-mode formats; play/pause, bounded seek controls and elapsed/duration display are implemented. Playback starts are cancelled safely when the player closes or the app is backgrounded.
- Persistent library data uses the Vega AsyncStorage integration. Up to eight saved sources restore playlist URLs and Xtream host/username; provider passwords remain in memory only and are not persisted. Playback uses bounded retries for transient network failures.
- **Merged:** PR #234 bounds Vega authentication, pairing and entitlement HTTP requests to 15 seconds, with regression tests for request/body timeouts and malformed/server-error responses. A failed refresh no longer silently deletes the anonymous session and creates a replacement identity that could orphan a permanently bound licence.
- **Merged:** PR #237 prevents stale Xtream series responses from overwriting a newly selected/closed series and enforces the 25 MB playlist limit using actual UTF-8 bytes. Vega type-check and all licensing, request-generation and playlist-size tests passed.
- Licensing refresh tokens and Xtream passwords persist only through the native `DriftKeyVault` TurboModule, using a non-exportable AES-GCM KeyVault key. Persistence fails closed unless KeyVault reports TEE protection. Generated TurboModule specs are checked in so a Vega SDK build can compile the bridge. Retail-device KeyVault validation is still required; a Virtual Device TEE label is not proof of hardware backing.
- Playback includes audio-track cycling, subtitle cycling and Fit/Fill/Stretch scaling.
- **Merged:** PR #134 adds Xtream Movies and Series browsing; PR #194 adds XMLTV Now/Next; PR #196 adds source-scoped favourites, recent history and VOD/episode progress; PR #199 uses the current Vega 0.83 storage API and prevents stale playback starts; PR #200 adds transport controls. Vega TypeScript CI passed for these changes.
- **Merged:** PR #241 integrates Amazon's Vega-patched Shaka Player 4.16.13 for HLS and DASH manifests, retaining direct URL playback for progressive streams. Detection now uses suffixes, path/query hints and a short manifest sniff for extensionless URLs. The official Amazon package is downloaded and SHA-256 verified at build time; all 33 Amazon patches are applied to upstream Shaka v4.16.13. This is build validation only: real provider streams, MPEG-TS sequence behavior, audio/subtitle UX, recovery and long-session playback still require Vega Virtual Device or retail-device testing.
- **Secure-storage path:** The native `DriftKeyVault` TurboModule uses Amazon Vega KeyVault AES-GCM with a non-exportable key and persists secrets only when `getSecurityLevel()` reports TEE. Generated TurboModule specs are checked in for an SDK build. Retail-device KeyVault validation is still required; a Virtual Device TEE label backed by SoftHSM is not proof of hardware protection. GCM authentication failures must be treated as secure-storage errors and must never create a replacement anonymous identity.


### Samsung Tizen and LG webOS packaged apps
- **Merged:** PR #124 integrates the Samsung Tizen AVPlay adapter, browser fallback, remote/media-key lifecycle, AVPlay error cleanup and shared TV-core regressions. Web TV app/core, Vega typecheck and Android CI passed before merge. Audio/subtitle selection, subtitle-off handling, Fit/Fill/Auto aspect controls, and buffering/completion status are implemented; Web TV App CI passed. Physical Tizen device validation and signed WGT packaging remain release gates.
- Shared TypeScript TV core and the packaged Tizen/webOS/Windows player support M3U/Xtream Live, Movies and Series catalogues, XMLTV Now/Next, search/category filtering, up to eight saved sources, source/profile-scoped favourites and recently watched history, and source/profile-scoped Continue Watching/resume for VOD and episodes. Live TV is intentionally excluded from seek/resume progress. Playback includes ±10 second seek, audio/subtitle selection and bounded retries for transient failures. The packaged player refuses to run in a normal desktop or phone browser.
- The packaged TV profile selector supports up to eight named profiles (24-character names) and Kids Mode, separating favourites, recent history and resume state by profile and hiding provider-labelled adult content in catalogues, series episodes and direct playback. Leaving Kids Mode requires a 6–12 digit PIN stored as a salted hash.
- Playback start/stop races are guarded so late browser/native play promises cannot restart a closed player; unsupported resume seeking falls back to the beginning instead of failing playback.
- **Merged Tizen work:** PR #124 wires Samsung AVPlay with browser fallback, surfaces AVPlay errors, adds TV remote/media-key behavior and expands shared M3U/Xtream regressions. PRs #143/#144 add audio/subtitle track selection, subtitle-off handling and Fit/Fill/Auto aspect controls; PR #149 exposes buffering and completion status. Web TV App CI passed for these changes. Physical Tizen validation and signed WGT packaging remain release gates.
- LG webOS uses a dedicated HTML-video adapter with playsinline playback, localized media errors, Fit/Fill sizing, and Back/close lifecycle handling. Audio/subtitle selection is available when the runtime exposes standard HTML media track APIs. Codec behavior and remote-control behavior still require SDK/emulator and physical-TV validation.
- Unsigned Tizen WGT and webOS IPK packages can be produced locally. Signing, store packaging and certification are not complete.

### Hisense VIDAA, Whale TV and Titan OS
- DRIFT stages TV-runtime app bundles for VIDAA, Whale TV and Titan OS from the shared packaged TV client. The player starts only when the matching TV runtime is detected: Hisense device APIs on VIDAA, Whale DeviceInfo on Whale TV, and the Titan SDK on Titan OS. Desktop and phone browsers are refused. These bundles are not a public website player.
- Unsigned zips can be produced locally for partner submission. Partner onboarding, physical-device playback, CORS/provider networking and store review remain release gates.

### Roku
- BrightScript/SceneGraph client supports M3U and Xtream Live/Movies/Series catalogues, series episode retrieval, XMLTV Now/Next, search/category filtering, persistent favourites and recently watched history, up to eight encrypted saved sources, up to eight profiles, Kids Mode with a 6–12 digit PIN, bounded playback retries, trick-play, seek, audio/subtitle cycling and native Video playback.
- **Merged:** PR #183 adds source-scoped Recently Watched history; PR #191 adds source-scoped VOD/episode watch progress, ContentNode playStart resume and a Continue Watching filter. Physical feed-size, timezone, remote/focus and playback behavior still require Roku device testing and certification.

### Other targets
- Windows has a native WinUI 3/WebView2 desktop shell with a staged WebView2 bundle, F11 fullscreen, WebView keyboard focus, cross-architecture build metadata and Windows CI. Store/MSIX signing, bridge lifecycle/security regression coverage, physical hardware/codec QA and controller validation remain outstanding. Xtream credentials and licensing refresh sessions are stored in Windows Credential Manager; the browser runtime retains only a non-secret account locator.
- Apple tvOS has a native SwiftUI/AVPlayer client with HTTPS M3U/M3U8 loading, Xtream Live/Movies/Series and episode browsing, Keychain-backed source credentials, up to eight saved sources, XMLTV Now/Next, search/category filtering, favourites, Recently Watched, Continue Watching/resume, and native audio/subtitle selection. Xtream EPG uses provider channel identifiers. The client now supports up to eight profiles with 24-character names, profile-scoped favourites/history/progress, Kids Mode label filtering, a Keychain-hashed PIN required to leave Kids Mode, and bounded AVPlayer retry. Adaptive recovery and provider/device QA remain outstanding. A manual tvOS CI dispatch is available for platform-branch validation.
- VIDAA, Whale TV and Titan OS now have TV-runtime app bundles with the shared player feature set. Partner access, physical-device validation and store review remain outstanding.
- Android-based Fire TV may share the Android app where device/API compatibility permits; Vega OS requires its separate client.
- Linux is not an approved DRIFT target. No Linux desktop or Linux TV client is in scope unless it is later approved.

### Commercial entitlement infrastructure
- Supabase schema and server-side device registration/revocation and entitlement snapshot functions are implemented. Entitlement resolution handles verified active, grace-period, billing-retry, expiry and revocation states; backend CI passed after the grace-period correction (PR #193).
- **Merged:** PR #236 gives website activation, checkout, pairing-status and billing-portal calls 15-second request/body timeouts, with regression tests for network stalls and invalid/server-error responses.
- Premium is purchased only on the official DRIFT website. Native store billing (Google Play, StoreKit, Amazon IAP) is intentionally unused. Website checkout, QR activation, trial eligibility, licensing UI and production Stripe/Supabase secret provisioning still require production configuration and end-to-end device testing. Purchases must remain disabled until those gates are completed.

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

Remaining work is validation and release engineering: Android/iOS physical-device QA, mobile UI/accessibility and provider playback coverage, Android-based Fire TV compatibility, macOS player diagnostics and packaging, Windows desktop packaging and hardware QA, Tizen physical-device QA and signed WGT, webOS physical-device QA and signed IPK, Vega adaptive HLS/DASH device validation and hardware-backed KeyVault, Roku device certification, VIDAA/Whale/Titan partner submission and physical-device QA, commercial end-to-end testing and production configuration, and platform certification. No platform is release-certified.
