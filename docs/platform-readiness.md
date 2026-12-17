# DRIFT platform readiness

**Review date:** 17 December 2026  
**Overall status:** Active development; no platform is release-certified.

## Current development state

### Android TV and Android phones/tablets
- Native Kotlin/Compose/Media3 app with separate TV and touch-first mobile product flavors.
- M3U/M3U8 URL and local-file imports, Xtream authentication, saved sources, profile-scoped favourites and Kids Mode, Live/Movies/Series catalogues, search/category filtering, XMLTV Now/Next, Continue Watching, and dedicated mobile playback controls.
- Android CI exercises shared Kotlin tests, Android unit tests, debug APK assembly and emulator UI smoke tests. Physical phone, tablet and TV validation is still required.

### iOS and iPadOS
- Native SwiftUI client with M3U/M3U8 and Xtream sources, Keychain-backed credentials, Live/Movies/Series catalogues, XMLTV Now/Next, profiles, favourites, Kids Mode, watch progress, Continue Watching and AVPlayer controls.
- XCTest and simulator CI are used for parser, persistence, profile, playback policy and source-setup coverage. Physical iPhone/iPad and representative provider testing remain release gates.

### macOS (Intel and Apple Silicon)
- Native SwiftUI desktop foundation with M3U/M3U8 URL loading, local playlist import, channel search, AVKit playback and a resizable desktop split-view layout.
- Xtream Codes, XMLTV EPG, saved sources, profile management/Kids Mode, audio/subtitle selection, advanced recovery, accessibility/localization, signing/notarization and physical-device QA remain outstanding.

### Fire TV Vega OS
- Separate React Native/Vega client; this is not the Android APK.
- M3U/Xtream Live, Movies and Series, XMLTV Now/Next, profile/source-scoped library and basic direct-stream playback are implemented.
- Adaptive HLS/DASH, secure credential persistence, protected parental controls, audio/subtitle selection, SDK packaging and physical-device QA remain outstanding.

### Browser-based TV, Samsung Tizen and LG webOS
- Shared TypeScript TV core and browser-runtime TV app support M3U/Xtream catalogues, XMLTV Now/Next, search/category filtering, favourites, recently watched and Continue Watching.
- Tizen has an AVPlay adapter; webOS uses the browser HTML-video path. Signed WGT/IPK packaging, physical-device QA and certification remain outstanding.

### Hisense VIDAA, Whale TV and Titan OS
- Added separate hosted-HTML5 deployment targets under `platforms/vidaa`, `platforms/whale` and `platforms/titan`. All three stage the shared browser TV client, which includes M3U/M3U8 and Xtream Live/Movies/Series catalogues, XMLTV Now/Next, search/category filtering, favourites, recent history, Continue Watching, browser playback and standard DOM remote navigation.
- Build/staging commands: `npm run stage:vidaa`, `npm run stage:whale`, and `npm run stage:titan` from `platforms/web-tv-app`; `npm run stage:tv` stages all five browser TV targets.
- These are hosted web-app targets, not native clients or signed packages. VIDAA requires partner onboarding for hosted app distribution; Whale TV and Titan OS require their respective partner portal submissions.
- Vendor-specific media APIs, remote key variants, device lifecycle, model/firmware compatibility, CORS/network behavior, physical-device QA, certification and store release remain open. No vendor-specific API is fabricated where current partner SDK access is required.

### Roku
- BrightScript/SceneGraph client supports M3U/Xtream Live/Movies/Series catalogues, XMLTV Now/Next, search/category filtering, persistent favourites/history and native Video playback.
- Multi-source management, profiles, parental controls, advanced player controls, audio/subtitle selection and certification remain outstanding.

### Windows
- Native WinUI 3/WebView2 desktop shell with staged WebView2 bundle and Windows CI.
- Store/MSIX signing, credential persistence, physical hardware/codec QA and full desktop UX remain outstanding.

### Apple tvOS
- Native SwiftUI/AVPlayer client with HTTPS M3U/M3U8, Xtream Live/Movies/Series, XMLTV Now/Next, search/category filters, Keychain-backed sources, favourites, history, Continue Watching and audio/subtitle selection.
- Profiles, Kids Mode, adaptive recovery and physical-device/provider QA remain outstanding.

### Commercial entitlement infrastructure
- Supabase schema and server-side device registration/revocation and entitlement snapshot functions are implemented.
- Google Play Billing, Apple StoreKit purchases/restores, Amazon billing, storefront configuration, receipt/token verification, webhook processing, trial eligibility, auth UX, licensing UI and production secret provisioning are not complete. Purchases must remain disabled until these are implemented and tested.

## Cross-platform engineering principles

- Keep playlist parsing, Xtream URL semantics and provider-independent rules covered by shared fixtures and regression tests.
- Keep credentials in platform-secure storage; do not persist provider secrets in plain text or logs.
- Bound remote playlist and XMLTV downloads, including responses without Content-Length.
- Treat successful CI builds as code validation only—not proof of codec compatibility, physical-device playback, accessibility, certification or store approval.
- Keep platform media engines and remote/focus behavior behind platform-specific adapters.

## Release gates

Before any platform is described as production-ready, complete automated critical-journey tests, physical-device validation, playback lifecycle/recovery checks, accessibility/privacy/security review, signing/packaging, store metadata, certification and submission.

**Current status:** No platform is release-certified.
