# Native iOS Client

The iOS application is a native SwiftUI client that links the Kotlin `DriftShared` framework from `:shared-core`.

## Prerequisites

- macOS with a supported Xcode installation and iOS Simulator SDK.
- JDK 17 for the Kotlin Multiplatform Gradle build.
- XcodeGen.

The project currently targets the Apple Silicon iOS Simulator architecture (`arm64`), matching the configured Kotlin `iosSimulatorArm64` target. Intel simulator builds are not configured.

## Generate and build

```sh
brew install xcodegen
xcodegen generate --spec platforms/ios/project.yml --project platforms/ios
xcodebuild \
  -project platforms/ios/DRIFT.xcodeproj \
  -scheme DRIFT \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  CODE_SIGNING_ALLOWED=NO \
  test
```

To build without running tests, use `build` instead of `test` and a generic iOS Simulator destination.

The Xcode pre-build script invokes `:shared-core:embedAndSignAppleFrameworkForXcode` and links `DriftShared.framework`.

## DRIFT device licensing

The iOS client now includes a Premium activation sheet. It creates a device-only installation UUID, uses Supabase anonymous authentication with the session stored in Keychain, displays the backend-issued DRIFT Device ID, generates a local QR code using Core Image, and refreshes the device-scoped entitlement. It never reads or sends a hardware MAC address. Supply `DRIFT_SUPABASE_URL` and `DRIFT_SUPABASE_ANON_KEY` as Xcode build environment variables; enable anonymous sign-ins in Supabase Auth. Production configuration and physical-device validation are still required.

## Current scope

The native client supports M3U/M3U8 URL and local document imports, Xtream Codes authentication, saved source configurations (up to eight playlists), Keychain-backed source credentials, Live/Movies/Series catalogues, search and category filtering, XMLTV Now/Next, up to eight local profiles (24-character names), profile-scoped favourites and Kids Mode, and per-profile local watch progress with Continue Watching and resume support. Kids Mode hides provider-labelled adult titles. A 6–12 digit PIN is stored as a salted Keychain hash and is required to disable Kids Mode, leave a Kids Mode profile, delete that profile, or change the PIN. This is a label filter, not a ratings authority.

Playback uses AVPlayer and includes transport controls, seeking for seekable media, audio and subtitle selection where exposed by the stream, playback speed, Fit/Fill/Stretch display modes, Picture in Picture where the device supports it, progress persistence, and bounded recovery from stalls and failed playback. Provider response variations, stream compatibility, and metadata availability remain provider-dependent.

## Validation and release gates

The iOS Simulator CI workflow builds the shared Kotlin framework, generates the Xcode project, and runs XCTest suites for adult-content policy, playback retry policy, saved-playlist persistence, profile behavior, and watch-progress storage. The iOS Simulator/XCTest workflow passed for the integrated PR #90 head.

This is not an App Store-ready release. Remaining work includes broader SwiftUI UI automation and accessibility/localization review, physical iPhone/iPad testing, representative provider and stream-format QA, lifecycle and long-session validation, privacy declarations, release signing/provisioning, store metadata, and App Store review. Watch progress and profile data are local to the device; cross-device synchronization is not implemented.
