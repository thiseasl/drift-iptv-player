# DRIFT Phase 3 — Complete TV platform scope

**Status:** Approved product scope; implementation and release validation are in progress.
**Scope:** Ten TV platform families. A platform is not complete merely because its code compiles or its package stages.

## Target platforms

| Platform | Implementation approach | Current known foundation | Remaining completion gates |
|---|---|---|---|
| Android TV / Google TV | Native Kotlin, Compose for TV and Media3 | Established Android TV app and shared Kotlin core | Complete core playback parity, D-pad UX, lifecycle/recovery, EPG and physical-device matrix |
| Amazon Fire TV (Android-based) | Reuse Android TV app where API/device compatibility permits | Android TV app foundation | Fire OS compatibility, remote/input behavior, Amazon packaging and device QA |
| Amazon Fire TV Vega OS | Separate React Native/Vega client | M3U/Xtream Live/Movies/Series, XMLTV Now/Next, source-scoped favourites/recent/Continue Watching, VOD/episode resume, play/pause and bounded seek controls; TypeScript CI passes | HLS/DASH Shaka/MSE playback, secure source credentials, profiles/Kids Mode, audio/subtitle selection, SDK packaging and physical-device QA |
| Samsung Tizen | TypeScript TV client with AVPlay adapter | Browser TV client, Tizen AVPlay adapter and widget metadata | Remote keys, additional buffering/recovery validation, signed WGT, physical-device QA and certification |
| LG webOS | TypeScript TV client with webOS media adapter | Browser TV client and webOS metadata/browser playback path | Dedicated media/lifecycle adapter, runtime-specific track support, Back/focus behavior, signed IPK, physical-device QA and certification |
| Apple TV (tvOS) | Native SwiftUI/tvOS client with AVPlayer and Siri Remote UX | M3U catalogue, XMLTV Now/Next, search/category filters, Keychain playlist/guide URL persistence, favourites, Recently Watched and device-wide Continue Watching/resume; tvOS App CI passes | Xtream, profiles/profile-scoped progress, Kids Mode, audio/subtitle controls, adaptive recovery, physical-device QA and App Store readiness |
| Roku TV | Native SceneGraph/BrightScript client | M3U/Xtream Live/Movies/Series, XMLTV Now/Next, search/category filters, encrypted single-source persistence, favourites, Recently Watched, VOD/episode Continue Watching/resume and bounded retries; Roku compiler CI passes | Multi-source management, profiles, parental controls, advanced player controls, audio/subtitle selection, physical-device QA and certification |
| Hisense VIDAA | Hosted HTML5 client | Shared browser TV client with VIDAA deployment staging | VIDAA partner access, model/firmware validation, media/remote behavior and hosted-store approval |

Panasonic Smart TVs are an additional discovery target, not a substitute for one of the eight platforms above. Panasonic model generations use different TV operating-system families and distribution paths; support must be scoped per OS and SDK rather than advertised as one universal Panasonic app.

| Whale TV | Hosted HTML5 client | Shared browser TV client with Whale deployment staging | Partner portal submission, model/OS remote/media validation and store QA |
| Titan OS | Hosted HTML5 client | Shared browser TV client with Titan deployment staging | Partner portal/SDK integration, model/OS remote/media validation and store QA |

## Shared acceptance contract

Every target must implement or explicitly document unsupported behavior for:

- M3U/M3U8 and Xtream source setup, validation and secure credential storage.
- Live TV, Movies and Series catalogue flows, categories and search.
- EPG Now/Next with timezone-safe and malformed-data handling.
- Favourites, watch progress, Continue Watching and profile isolation where the platform supports local persistence.
- Playback states, play/pause, seek, resume, bounded recovery and cleanup on navigation/background.
- Audio/subtitle selection and aspect-ratio controls where exposed by the platform media API.
- Full remote-control navigation, visible focus, Back behavior and accessibility.
- Automated unit/contract/UI checks and deterministic CI packaging.
- Representative physical-device playback, including HLS/DASH and supported provider formats.
- Signing, privacy/policy review, store assets, certification and submission.

## Delivery order

TV implementation can progress in parallel with Phases 1 and 2 when it does not destabilize shared player contracts or mobile releases:

1. Finish Android TV and Android-based Fire TV parity alongside the core player.
2. Finish Vega VOD/Series and playback alongside mobile validation.
3. Finish Tizen AVPlay and webOS media adapters, remote UX and signed packaging.
4. Complete Roku VOD/Series/EPG and recovery.
5. Build the tvOS client from the iOS foundation.
6. Implement VIDAA after SDK access and device/distribution feasibility are confirmed.

## Release reporting rules

- Distinguish code foundation, CI validation, physical-device QA, certification and store release.
- Never call a platform supported or production-ready based only on a successful build.
- Do not claim physical-device validation or certification without recorded evidence.
- Keep additional targets such as Whale TV, Titan OS and Windows as separate future candidates unless they are explicitly added to the committed release scope.
