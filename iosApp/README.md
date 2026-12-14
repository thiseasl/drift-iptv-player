# Native iOS Client

The iOS application is a native SwiftUI client that links the Kotlin `DriftShared` framework from `:shared-core`.

## Prerequisites

- macOS with a supported Xcode installation and iOS Simulator SDK.
- JDK 17 for the Kotlin Multiplatform Gradle build.
- XcodeGen.

## Generate and build

```sh
brew install xcodegen
xcodegen generate --spec iosApp/project.yml --project iosApp
xcodebuild \
  -project iosApp/DRIFT.xcodeproj \
  -scheme DRIFT \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

The project targets the Apple Silicon iOS Simulator architecture (`arm64`), matching the configured Kotlin `iosSimulatorArm64` target. Intel simulator builds are not configured.

The Xcode pre-build script invokes `:shared-core:embedAndSignAppleFrameworkForXcode` and links `DriftShared.framework`.

## Current scope

The native client presents a segmented M3U/Xtream source selector, restores the last successfully connected source on launch, and supports M3U/M3U8 URL entry, URLSession download, the shared Kotlin M3U parser, Keychain storage, catalogue search and AVPlayer playback for supported streams, including stalled/failed playback feedback and a retry action. It also supports Xtream Codes server/username/password connection, account authentication, live and VOD category mapping, live and movie stream URL construction, and separate live/movie catalogue loading. Xtream credentials are stored separately in the iOS Keychain. For Xtream live catalogues, users can download the provider XMLTV feed, which is parsed incrementally from a temporary file and mapped to live channels by EPG channel ID; the catalogue displays current and next programme titles. M3U playlist users can also provide a separate XMLTV guide URL; DRIFT parses the downloaded XML incrementally and matches programmes to playlist `tvg-id` values.

Cross-device progress sync, cross-device progress sync and parental-profile controls; local profile creation, selection, rename and deletion are implemented, playback features beyond the current AVPlayer controls (including subtitle delay and richer stream diagnostics), localization, a full accessibility review, simulator UI tests, physical-device/provider QA, signing and App Store submission remain outstanding. Local watch progress is now persisted per item in UserDefaults, used to resume movies and episodes, and surfaced in Continue Watching when the matching catalogue item is loaded. Progress remains on this device; it is not synchronized across devices. XMLTV guide availability and channel matching remain provider-dependent. Xtream live, VOD and series catalogues are implemented, including season/episode retrieval and episode playback URL construction; provider-specific response variations and playback compatibility still require broader testing. This is not an App Store-ready release.
