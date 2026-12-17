# DRIFT TV platform scope

**Status:** Approved product scope; implementation and release validation are in progress.

## Target platforms

The committed TV portfolio includes Android TV / Google TV, Android-based Fire TV, Fire TV Vega OS, Samsung Tizen, LG webOS, Apple TV (tvOS), Roku TV, Hisense VIDAA, Whale TV and Titan OS. Windows and desktop platforms are tracked separately.

| Platform | Implementation approach | Current foundation | Remaining completion gates |
|---|---|---|---|
| Android TV / Google TV | Native Kotlin, Compose for TV and Media3 | Established Android TV app | Complete playback parity, D-pad UX, lifecycle/recovery, EPG and physical-device matrix |
| Amazon Fire TV (Android-based) | Reuse Android TV app where compatible | Android TV app foundation | Fire OS compatibility, remote/input behavior, Amazon packaging and device QA |
| Amazon Fire TV Vega OS | Separate React Native/Vega client | M3U/Xtream catalogues, XMLTV Now/Next, library state and basic direct-stream playback | Adaptive HLS/DASH, secure credentials, protected parental controls, audio/subtitles, SDK packaging and device QA |
| Samsung Tizen | TypeScript TV client with AVPlay adapter | Browser TV client, Tizen AVPlay and widget metadata | Signed WGT, physical-device QA and certification |
| LG webOS | TypeScript TV client with browser media path | Browser TV client and webOS metadata | Dedicated media/lifecycle adapter, signed IPK, physical-device QA and certification |
| Apple TV (tvOS) | Native SwiftUI/tvOS client with AVPlayer | Native app with Xtream, EPG, library and track selection | Profiles, Kids Mode, adaptive recovery and device QA |
| Roku TV | Native SceneGraph/BrightScript client | Native catalogue, EPG, history and VOD resume | Multi-source, profiles, parental controls, advanced controls, audio/subtitles and certification |
| Hisense VIDAA | Hosted HTML5 client | Shared browser TV app with VIDAA deployment staging | VIDAA partner access, model/firmware validation, media/remote behavior and hosted-store approval |
| Whale TV | Hosted HTML5 client | Shared browser TV app with Whale deployment staging | Partner portal submission, model/OS remote/media validation and store QA |
| Titan OS | Hosted HTML5 client | Shared browser TV app with Titan deployment staging | Partner portal/SDK integration, model/OS remote/media validation and store QA |

## Shared acceptance contract

Every target must implement or explicitly document unsupported behavior for:

- M3U/M3U8 and Xtream source setup, validation and secure credential handling.
- Live TV, Movies and Series catalogue flows, categories and search.
- EPG Now/Next with timezone-safe and malformed-data handling.
- Favourites, watch progress, Continue Watching and profile isolation where supported.
- Playback states, play/pause, seek, resume, bounded recovery and cleanup on navigation/background.
- Audio/subtitle selection and aspect-ratio controls where exposed by the platform media API.
- Full remote-control navigation, visible focus, Back behavior and accessibility.
- Automated unit/contract/UI checks and deterministic CI packaging or staging.
- Representative physical-device playback and platform-specific signing, certification and store review.

## Delivery order

1. Keep Android TV and Android-based Fire TV parity moving with core player work.
2. Finish Vega adaptive playback and secure source persistence.
3. Finish Tizen AVPlay and webOS media/lifecycle adapters.
4. Close Roku and tvOS feature gaps.
5. Validate VIDAA, Whale TV and Titan OS hosted deployments with vendor partner access and representative hardware.

## Release reporting rules

Distinguish code foundation, CI validation, physical-device QA, certification and store release. A successful build or static staging operation is not proof of device playback or store approval. Do not claim certification without recorded evidence.
