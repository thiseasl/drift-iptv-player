# DRIFT platform readiness

**Review date:** 15 December 2026  
**Overall status:** Active development; no platform is release-certified.

## Current development state

### Android TV and Android phones/tablets
- Native Kotlin/Compose/Media3 app with separate TV and touch-first mobile product flavors.
- M3U/M3U8 URL and local-file imports, Xtream authentication, saved sources, profile-scoped favourites and Kids Mode, Live/Movies/Series catalogues, search/category filtering, XMLTV Now/Next, Continue Watching, and dedicated mobile playback controls.
- Recent merged work includes bounded playlist/XMLTV downloads, bounded playback retry policies, profile switching/creation fixes, series episode progress and Continue Watching, Kids Mode enforcement for already-open content, and profile-scoped recent searches on Android.
- Android CI exercises shared Kotlin tests, Android unit tests, debug APK assembly and emulator UI smoke tests. Physical phone, tablet and TV validation is still required.
- **Merged:** PR #124 integrates the Samsung Tizen AVPlay adapter, browser fallback, remote/media-key lifecycle, AVPlay error cleanup and shared TV-core regressions. Web TV app/core and Vega typecheck plus Android CI passed before merge. Physical Tizen device validation and signed WGT packaging remain release gates.

### iOS and iPadOS
- Native SwiftUI client with M3U/M3U8 and Xtream sources, Keychain-backed credentials, Live/Movies/Series catalogues, XMLTV Now/Next, profiles, favourites, Kids Mode, watch progress, Continue Watching, and AVPlayer controls.
- Recent merged work includes bounded playlist/XMLTV downloads, progress persistence on app backgrounding, profile-state isolation, series episode Continue Watching, Kids Mode enforcement against already-open content, and profile-scoped recent searches.
- XCTest and simulator CI are used for parser, persistence, profile, playback policy and source-setup coverage. Physical iPhone/iPad and representative provider testing remain release gates.

### Fire TV Vega OS
- Separate React Native/Vega client; this is not the Android APK.
- Live M3U/Xtream catalogue and native Vega media playback foundation are present.
- **Open work:** PR #134 carries Xtream Movies and Series browsing, categories, series episodes and native playback URL handling on the latest mainline. Vega TypeScript CI has passed; Android CI is running. Vega SDK packaging and physical-device playback remain outstanding.

### Browser-based TV, Samsung Tizen and LG webOS
- Shared TypeScript TV core and browser-runtime TV app provide M3U/Xtream live catalogue foundations, filtering and browser playback.
- **Merged Tizen work:** PR #124 wires Samsung AVPlay with browser fallback, surfaces AVPlay errors, adds TV remote/media-key behavior and expands shared M3U/Xtream regressions. Web TV app/core CI, Vega typecheck and Android CI passed before merge.
- LG webOS currently uses the browser HTML-video path and Back-key handling. Device lifecycle, codec and remote-control behavior require webOS SDK/emulator and physical-TV validation.
- Tizen WGT and webOS IPK packaging, signing and store certification are not complete.

### Roku
- BrightScript/SceneGraph client foundation supports M3U and Xtream live TV setup, category mapping, stream URL construction and playlist validation.
- Roku CI has passed for the current foundation. VOD/series/EPG expansion, physical-device playback and certification remain outstanding.

### Other targets
- VIDAA, Whale TV, Titan OS, Windows and Apple tvOS do not yet have complete native clients. Each requires platform-specific SDK access, implementation, device validation and distribution review.
- Android-based Fire TV may share the Android app where device/API compatibility permits; Vega OS requires its separate client.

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

**Current merge gates:** PR #134 (Fire TV Vega), #135 (Android mobile Xtream UI coverage), #136 (cross-platform Xtream URL validation), #137 (Phase 3 TV scope), #138 (Android emulator CI hardening) and #139 (Roku VOD/Series) are open. Do not mark a platform complete until all required CI checks pass and platform-specific device validation is recorded.
