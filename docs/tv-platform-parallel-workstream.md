# DRIFT TV platform parallel workstream

This workstream can progress while Core Player Functionality and the iOS/Android mobile applications remain the active delivery priorities. TV work must not block or destabilize those tracks. Implement independent platform adapters, catalogue features and CI coverage concurrently; defer only work that requires unresolved core contracts or would destabilize mobile playback.

## Platform strategy

| Platform | Reuse strategy | Platform-specific runtime |
| --- | --- | --- |
| Android TV | Existing native Android TV app and shared Kotlin core | Media3/ExoPlayer, Compose for TV, D-pad focus, Android TV lifecycle |
| Android-based Fire TV | Reuse Android TV app where device/API compatibility permits | Amazon remote/input and Appstore validation |
| Fire TV Vega OS | Separate Vega app; reuse TypeScript web-TV core | React Native for Vega, Kepler media APIs, Shaka/MSE for adaptive streaming |
| Samsung Tizen | Reuse browser client and TypeScript catalogue/core | Samsung AVPlay, Tizen remote keys, widget packaging/signing |
| LG webOS | Reuse browser client and TypeScript catalogue/core | webOS media capabilities, remote Back/focus, IPK packaging/signing |
| Roku | Dedicated existing SceneGraph client | BrightScript, Roku media player, Roku remote and certification |

VIDAA, Whale TV, Titan OS and tvOS remain separate discovery/implementation targets. They must not be described as supported until a runnable client, platform-specific playback and input handling, automated checks, and device validation exist.

## Shared product contract

Keep these concepts consistent across platform clients:

- **Sources:** M3U/M3U8 and Xtream Codes, with credentials handled as secrets and never logged.
- **Catalogue:** stable item IDs, Live/Movies/Series types, category/group metadata, logos and EPG identifiers.
- **EPG:** programme start/end timestamps, current/next lookup, timezone-safe display and malformed-entry handling.
- **Playback:** explicit loading/ready/playing/paused/buffering/ended/failed states; bounded retry with retry classification; user-visible errors; cleanup on navigation/background.
- **User data:** favourites, watch progress, Continue Watching and profile isolation, with Kids Mode filtering applied before display/search.
- **Remote UX:** predictable focus order, visible focus indication, Back behavior, play/pause/seek and channel navigation without requiring a pointer.

The Kotlin shared-core and TypeScript web-TV core are separate implementations today. Keep their behavior aligned with shared fixture cases and parity tests; do not assume Kotlin binaries can run on Tizen, webOS, Vega or Roku.

## Delivery sequence

### Parallel groundwork (safe alongside mobile/core work)
1. Keep platform readiness documentation accurate and distinguish implemented foundations from release-ready apps.
2. Strengthen TypeScript core parity tests for malformed/large M3U playlists, duplicate IDs, URL validation, credential encoding and Xtream endpoint construction.
3. Add deterministic web-TV client tests for remote navigation, source loading, playback state transitions and cleanup.
4. Add platform adapter contract tests with mocked AVPlay/browser media APIs.
5. Keep build/staging scripts deterministic and avoid requiring proprietary SDK credentials for ordinary CI.

### TV implementation in parallel with core and mobile
1. Complete Android TV / Android Fire TV playback, remote navigation, lifecycle, EPG and device coverage.
2. Complete Vega HLS/DASH playback using the supported Shaka/MSE path, then VOD/Series/EPG, secure persistence and device QA.
3. Complete Tizen AVPlay track controls, remote-key handling, buffering/recovery validation and signed package validation.
4. Complete webOS media/lifecycle adapter, track controls, remote navigation and signed package validation.
5. Complete Roku saved sources, secure credential storage, watch progress and further playback recovery validation (VOD/Series, XMLTV Now/Next, search and category filtering are implemented).
6. Assess VIDAA, Whale TV, Titan OS and tvOS only against actual SDK access, media capabilities and store requirements.

## Definition of done per TV platform

A platform is not complete merely because TypeScript compiles or a package stages. Require:

- Source setup and secure persistence.
- Live, VOD and Series catalogue flows (where the platform is in scope).
- Search, categories, favourites and watch progress.
- EPG Now/Next with malformed-data handling.
- HLS and DASH where the device/runtime supports them, plus explicit unsupported-format behavior.
- Playback controls, audio/subtitle tracks where exposed by the platform, bounded recovery and lifecycle cleanup.
- Full remote-control navigation and accessibility/focus checks.
- Unit/contract tests and CI build/package validation.
- Representative emulator and physical-device playback checks.
- Store signing, privacy/policy review, assets and submission readiness.

Physical-device testing, developer portal credentials, signing certificates and store approval are external release gates; CI success must never be reported as proof of those gates.
