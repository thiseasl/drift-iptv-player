# DRIFT platform readiness

## Current state

The repository currently contains:
- A native Android TV variant using Kotlin, Compose for TV, Room and Media3.
- A touch-first Android phone/tablet `mobile` flavor with M3U URL, local M3U/M3U8 file and Xtream setup; secure source storage; up to three saved playlists with switch, rename and delete; searchable/filterable Live/Movies/Series catalogues; profile create/rename/delete with kids-profile filtering; profile-scoped favourites; cached EPG Now/Next; movie/episode Continue Watching; adaptive cards; and dedicated touch playback controls. Android file import, playlist management, mobile profile management, Kids Mode content filtering, playback retry handling and emulator smoke coverage are merged. The PR validation passed shared-core tests, Android unit tests, debug APK assembly and Android emulator UI smoke tests. Physical-device and release QA remain outstanding.
- A Kotlin Multiplatform `:shared-core` module for channel models, M3U parsing and Xtream category-prefix filtering.
- A native SwiftUI iOS/iPadOS client with M3U/Xtream Live/VOD/Series catalogues, XMLTV Now/Next, Keychain credentials, local M3U/M3U8 document import, up to three saved playlists, per-profile Kids Mode, favourites/watch progress, and AVPlayer transport, track, speed, display and bounded recovery controls. These changes are integrated on `main` through PR #90. Both Android CI and iOS Simulator/XCTest workflows passed on the PR head before merge; post-merge `main` workflows are being rerun. The iOS app is not yet release-validated.
- A TypeScript browser-runtime TV client foundation with M3U/Xtream live catalogue loading, search, category filtering, basic browser playback and keyboard/remote focus navigation.
- A Roku BrightScript/SceneGraph client with M3U and Xtream live TV setup, live category mapping, stream URL construction and improved playlist validation. PR #82 merged after Roku SceneGraph/BrightScript CI passed; physical-device playback and certification remain outstanding.

These are development foundations, not store-ready releases. The Android app is not a universal binary for other TV operating systems. A successful CI build does not verify physical-device playback, accessibility, certification or store approval.

## Requested targets

| Target | Current implementation | Work required |
| --- | --- | --- |
| Android TV | Native Android TV app exists (`minSdk 29`, `targetSdk 36`) | Finish device QA, release signing, store assets, privacy/policy review, and Play submission. |
| Android phones/tablets | Touch-first `mobile` flavor with separate application ID; M3U URL, local M3U/M3U8 file and Xtream sources; up to three saved playlists with switch/rename/delete; searchable/filterable catalogues; favourites; cached EPG Now/Next; Continue Watching; series browsing; adaptive cards; touch playback controls. Core mobile source, playlist, profile, catalogue, retry and UI smoke-test work is integrated in PR #90. Android PR validation passed unit tests, APK assembly and emulator UI smoke tests. | Add Compose UI/accessibility coverage; complete compact/foldable/tablet layout review, lifecycle/background/PiP assessment, physical-device/provider QA, privacy review, release signing, store assets and Play submission. |
| Fire TV (Android-based models) | Android app targets API 36; no Fire TV device QA | The current APK may install on Android-based Fire TV models meeting `minSdk 29`, but no Amazon-specific build or device testing has been done. Fire OS 6/7 are below the minimum; check Amazon APIs, remote input, and Appstore requirements. |
| Fire TV (Vega OS models) | Separate React Native 0.83 / Vega 2.0 client foundation merged under `platforms/vega/`; M3U/Xtream live catalogue, remote-focus list, and W3C media-player direct URL playback path. | Complete Shaka/MSE integration for HLS/DASH, verify Vega SDK/VPKG build, test on Vega Virtual Device and physical Vega Fire TV, finish VOD/series/EPG and secure credential storage, then complete Appstore certification and publishing. TypeScript CI alone is not device or SDK validation. |
| Samsung Smart TV (Tizen) | Browser-runtime client includes an AVPlay adapter, Tizen widget manifest and automated staging of the static bundle plus `config.xml`. | Validate on Tizen SDK/emulator and physical TVs; add remote-key registration, media-track controls, codec coverage, icon/store assets, certificate profile, signed `.wgt` and Seller Office submission. |
| LG Smart TV (webOS) | Browser-runtime client includes webOS `appinfo.json`, Back-key handling and automated static-bundle staging. HTML video is used as the initial media path. | Validate media/lifecycle behavior on webOS SDK and physical TVs; add icon/store assets, any required media adapter, signed `.ipk` packaging and Seller Lounge submission. |
| VIDAA | No VIDAA project | Obtain VIDAA partner/developer access and its supported SDK, implement the client and playback integration, test on VIDAA devices, then complete partner-led app review and publishing. |
| Roku | BrightScript/SceneGraph client with M3U and Xtream live TV setup, category mapping, stream URL construction and playlist validation (PR #82 merged; Roku CI passed). | Add VOD/series/EPG, saved sources, secure credential storage and playback recovery; test on physical Roku devices and complete Roku certification. |
| Microsoft Store | No Windows project | Create a Windows client and package it for Store distribution (for example MSIX), test playback and remote/keyboard use, then submit through Partner Center. |
| Apple App Store | Native SwiftUI iOS/iPadOS client: M3U/Xtream Live/VOD/Series, XMLTV Now/Next, Keychain, local M3U/M3U8 document import, Live/Movies/Series filtering, local profiles/favourites/watch progress, and AVPlayer transport, audio/subtitle, speed, Fit/Fill/Stretch and recovery controls. Saved-playlist management (up to three), per-profile Kids Mode and bounded playback recovery are integrated in PR #90. iOS Simulator/XCTest validation passed on the PR head; post-merge CI is rerunning. | Complete iOS Simulator build validation, XCTest/UI automation, accessibility/localization, physical-device/provider QA, signing, privacy declarations and App Store Connect submission. If Apple TV is intended, add a separate tvOS target. |
| Whale TV | No Whale TV project | Obtain partner portal access and device/API materials, implement the Whale TV app, validate supported codecs and input behavior, and complete Whale TV certification. |
| Titan OS | No Titan OS project | Obtain Titan OS partner access and current technical requirements, build the platform client, test on supported TVs, and complete partner review/publishing. |

## Shared work and platform boundaries

The playlist formats, Xtream endpoint model, category semantics, playback
state, and product rules should be specified once and covered by cross-platform
fixtures. The merged Kotlin shared core currently covers channel models, M3U
parsing and category-prefix filtering for Android and Apple clients. A separate
TypeScript package at `platforms/web-tv-core` covers the initial M3U,
category-filter and Xtream URL rules, and `platforms/web-tv-app` provides a
browser-runtime client foundation for live catalogue browsing and playback.
Neither package is a certified or feature-complete application for its target
platforms. Each client still needs platform-specific focus navigation, storage,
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
