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

The project targets the Apple Silicon iOS Simulator architecture (`arm64`), matching the configured Kotlin `iosSimulatorArm64` target. Intel simulator builds are not configured.

The Xcode pre-build script invokes `:shared-core:embedAndSignAppleFrameworkForXcode` and links `DriftShared.framework`.

## Current scope

The initial client supports M3U/M3U8 URL entry, URLSession download, the shared Kotlin M3U parser, Keychain storage, catalogue search and AVPlayer playback for supported streams.

Xtream account setup, full Live/VOD/series flows, EPG, profiles, watch progress, advanced playback controls, localization, accessibility review, simulator UI tests, physical-device QA, signing and App Store submission remain outstanding. This is not an App Store-ready release.
