# DRIFT platform readiness

**Review date:** 17 December 2026  
**Overall status:** Active development; no platform is release-certified.

## Current development state

### Android TV and Android phones/tablets
- Native Kotlin/Compose/Media3 app with separate TV and touch-first mobile product flavors.
- M3U/M3U8 URL and local-file imports, Xtream authentication, saved sources, profile-scoped favourites and Kids Mode, Live/Movies/Series catalogues, search/category filtering, XMLTV Now/Next, Continue Watching, and dedicated mobile playback controls.
- Recent merged work includes bounded playlist/XMLTV downloads, bounded playback retry policies, profile switching/creation fixes, series episode progress and Continue Watching, Kids Mode enforcement for already-open content, and profile-scoped recent searches on Android.
- Android CI exercises shared Kotlin tests, Android unit tests, debug APK assembly and emulator UI smoke tests. PR #176 adds UI regression coverage proving malformed M3U URLs and Xtream server URLs with embedded credentials are rejected before network access. PR #175 restores Skip Intro after seeking backwards. Both were merged on 16 December 2026 after the full Android CI workflow passed. Physical phone, tablet and TV validation is still required.
- **Merged:** PR #124 integrates the Samsung Tizen AVPlay adapter, browser fallback, remote/media-key lifecycle, AVPlay error cleanup and shared TV-core regressions. Web TV app/core, Vega typecheck and Android CI passed before merge. Audio/subtitle selection, subtitle-off handling, Fit/Fill/Auto aspect controls, and buffering/completion status are implemented; Web TV App CI passed. Physical Tizen device validation and signed WGT packaging remain release gates.

### iOS and iPadOS
- Native SwiftUI client with M3U/M3U8 and Xtream sources, Keychain-backed credentials, Live/Movies/Series catalogues, XMLTV Now/Next, profiles, favourites, Kids Mode, watch progress, Continue Watching, and AVPlayer controls.
- Recent merged work includes bounded playlist/XMLTV downloads, progress persistence on app backgrounding, profile-state isolation, series episode Continue Watching, Kids Mode enforcement against already-open content, and profile-scoped recent searches.
- XCTest and simulator CI are used for parser, persistence, profile, playback policy and source-setup coverage. Physical iPhone/iPad and representative provider testing remain release gates.

### Fire TV Vega OS
- Separate React Native/Vega client; this is not the Android APK.
- Live M3U/Xtream catalogue and native Vega media playback foundation are present.
- **Merged:** PR #134 adds Xtream Movies and Series browsing, category mapping/filtering, series episodes and native playback URL handling. Android and Vega TypeScript CI passed before merge. Vega SDK packaging, Shaka/MSE adaptive playback and physical-device playback remain outstanding.

### Browser-based TV, Samsung Tizen and LG webOS
- Shared TypeScript TV core and browser-runtime TV app support M3U/Xtream Live, Movies and Series catalogues, XMLTV Now/Next, search/category filtering, source-scoped favourites and recently watched history, and source-scoped Continue Watching/resume for VOD and episodes. Live TV is intentionally excluded from seek/resume progress.
- **Merged Tizen work:** PR #124 wires Samsung AVPlay with browser fallback, surfaces AVPlay errors, adds TV remote/media-key behavior and expands shared M3U/Xtream regressions. PRs #143/#144 add audio/subtitle track selection, subtitle-off handling and Fit/Fill/Auto aspect controls; PR #149 exposes buffering and completion status. Web TV App CI passed for these changes. Physical Tizen validation and signed WGT packaging remain release gates.
- LG webOS currently uses the browser HTML-video path and Back-key handling; audio/subtitle selection is available when the runtime exposes standard HTML media track APIs. A dedicated webOS lifecycle/media adapter, codec behavior and remote-control behavior still require SDK/emulator and physical-TV validation.
- Tizen WGT and webOS IPK packaging, signing and store certification are not complete.

### Roku
- BrightScript/SceneGraph client supports M3U and Xtream Live/Movies/Series catalogues, series episode retrieval, XMLTV Now/Next, search/category filtering, persistent favourites and recently watched history, encrypted single-source persistence, bounded playback retries and native Video playback.
- **Merged:** PR #183 adds source-scoped Recently Watched history, recorded only after the Video node enters its playing state. Roku SceneGraph CI passed. Physical feed-size, timezone, remote/focus and playback behavior still require Roku device testing. Multi-source management, profiles, resume-from-position progress, parental controls, advanced player controls, audio/subtitle selection and certification remain outstanding.

### Other targets
- Apple tvOS has a native SwiftUI/AVPlayer foundation (PR #161) with HTTPS M3U/M3U8 loading, basic EXTINF parsing, channel search/category filtering, Keychain-backed playlist URL persistence, favourites, Recently Watched history and Continue Watching/resume positions (PRs #184 and #186). Progress and history are currently device-wide rather than profile-scoped. Xtream, XMLTV EPG, profiles, Kids Mode, audio/subtitle UI, adaptive recovery and provider/device QA remain outstanding.
- VIDAA, Whale TV, Titan OS and Windows do not yet have complete native clients. Each requires platform-specific SDK access, implementation, device validation and distribution review.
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

**Current merge gates:** The identified Android feature PRs #175 and #176 have been merged; the post-merge Android CI run is queued and must complete successfully on main. Remaining work is implementation and validation: Android emulator reliability on main, physical-device QA for Android/iOS, Tizen physical-device QA and signed WGT, webOS media adapter and signed IPK, Vega adaptive playback and SDK packaging, Roku saved sources/security and physical-device QA, tvOS feature parity, VIDAA/Whale/Titan/Windows feasibility, and platform certification. No platform is release-certified.
