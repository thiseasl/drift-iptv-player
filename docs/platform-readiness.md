# DRIFT platform readiness

## Current state

The repository currently builds one native app: Android TV, using Kotlin,
Compose for TV, Room, and Media3. The settings flow also supports M3U and
Xtream Codes playlists. The Android app is not a universal binary that can be
installed on other TV operating systems.

The project has no platform projects, signing profiles, store listings, or
device certification results for the other targets below. A successful Android
build does not verify playback or remote navigation on another operating
system.

## Requested targets

| Target | Current implementation | Work required |
| --- | --- | --- |
| Android TV | Native Android TV app exists (`minSdk 29`, `targetSdk 36`) | Finish device QA, release signing, store assets, privacy/policy review, and Play submission. |
| Android phones/tablets | Initial touch-first variant implemented in `:app` as the `mobile` product flavor, with application ID suffix `.mobile`; M3U/Xtream setup, catalogue refresh/search, and TV/VOD playback are present. | Complete series detail/episode UX, adaptive phone/tablet layouts, mobile player controls, accessibility and lifecycle review, device QA, separate store assets, privacy/policy review, release signing, and Play submission. |
| Fire TV (Android-based models) | Android app targets API 36; no Fire TV device QA | The current APK may install on Android-based Fire TV models meeting `minSdk 29`, but no Amazon-specific build or device testing has been done. Fire OS 6/7 are below the minimum; check Amazon APIs, remote input, and Appstore requirements. |
| Fire TV (Vega OS models) | Not implemented | Vega is a separate target and cannot run this Android APK; create a Vega app using its current SDK and publishing flow. |
| Samsung Smart TV (Tizen) | No Tizen project | Build a TV web app with Tizen APIs, remote input and media playback integration; add Tizen packaging, certificate profile, simulator/device testing, and Seller Office submission. |
| LG Smart TV (webOS) | No webOS project | Build and package a webOS TV app, wire webOS media/lifecycle APIs and remote input, test in simulator and on a TV, then submit through LG Seller Lounge. |
| VIDAA | No VIDAA project | Obtain VIDAA partner/developer access and its supported SDK, implement the client and playback integration, test on VIDAA devices, then complete partner-led app review and publishing. |
| Roku | No Roku project | Build a separate BrightScript/SceneGraph client and Roku video player integration; test with the Roku developer tools/device and complete Roku certification. |
| Microsoft Store | No Windows project | Create a Windows client and package it for Store distribution (for example MSIX), test playback and remote/keyboard use, then submit through Partner Center. |
| Apple App Store | No iOS/iPadOS project | Create a Swift/SwiftUI client, implement iPhone/iPad playback and setup UX, build and test in Xcode, configure signing, and submit through App Store Connect. If Apple TV is also intended, add and test a separate tvOS target. |
| Whale TV | No Whale TV project | Obtain partner portal access and device/API materials, implement the Whale TV app, validate supported codecs and input behavior, and complete Whale TV certification. |
| Titan OS | No Titan OS project | Obtain Titan OS partner access and current technical requirements, build the platform client, test on supported TVs, and complete partner review/publishing. |

## Shared work and platform boundaries

The playlist formats, Xtream endpoint model, category semantics, playback
state, and product rules should be specified once and covered by cross-platform
fixtures. Each client still needs platform-specific focus navigation, storage,
video playback, lifecycle behavior, and packaging. Tizen, webOS, VIDAA, Whale
TV, and Titan OS have web-oriented development paths, but that does not make
their apps interchangeable: APIs, media engines, supported browser features,
certification, and partner access vary.

Android TV and Android-based Fire TV can share much of the Android client.
Fire TV devices using Vega OS cannot install the Android APK and need a Vega
target. Roku needs a BrightScript/SceneGraph app. Apple's mobile App Store
target needs an Apple project and toolchain. The Windows Store target needs a
Windows package and testing environment.

Direct playlist access from a web app also needs a compatibility check for
provider CORS rules, authentication, certificates, and stream formats. A
browser client must not claim playback compatibility just because a URL works
in the Android app; Android currently uses native HTTP and Media3 playback.

## Release gates

For every platform, mark the target ready only after:

1. The source setup, playlist selection, expiration display, and error states
   work with M3U and Xtream sources.
2. Category browsing, search, favourites, series/episode navigation, and
   settings work with that platform's remote or input method.
3. Live, HLS, DASH, and progressive playback formats are checked on supported
   devices, with audio/subtitles and resume behavior verified where supported.
4. Credentials are stored and cleared using that platform's secure storage
   rules, and uninstall behavior meets its store requirements.
5. The app passes the platform's current certification checklist and has its
   own signed package, store metadata, screenshots, and privacy declarations.

## Platform documentation

- [Samsung Smart TV development](https://developer.samsung.com/smarttv/develop)
- [LG webOS TV getting started](https://webostv.developer.lge.com/develop/getting-started)
- [VIDAA developer information](https://www.vidaa.com/)
- [Roku developer program](https://developer.roku.com/develop)
- [Amazon Fire TV development](https://developer.amazon.com/docs/fire-tv/)
- [Amazon Vega developer portal](https://www.developer.amazon.com/apps-and-games)
- [Microsoft Store publishing](https://learn.microsoft.com/windows/apps/publish/get-started)
- [Apple iOS development](https://developer.apple.com/ios/get-started/)
- [Apple tvOS development](https://developer.apple.com/tvos/get-started/)
- [Whale TV developer portal](https://developer.whaletv.com/partnerportal/)
- [Titan OS partner portal](https://www.titanos.tv/partner-portal)
