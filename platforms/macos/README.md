# Native macOS Client

DRIFT for macOS is an early native SwiftUI desktop client using AVKit/AVPlayer. It supports remote M3U URL loading, local M3U file import, channel search, category filtering, favourites, recently watched, Continue Watching and playback resume. Library state is stored by profile key, but profile switching is not yet exposed in the UI.

## Build

Requires macOS 14+, Xcode and XcodeGen.

```sh
brew install xcodegen
xcodegen generate --spec platforms/macos/project.yml --project platforms/macos
xcodebuild -project platforms/macos/DRIFTmacOS.xcodeproj -scheme DRIFTmacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

The shared Kotlin module now declares both `macosX64` (Intel) and `macosArm64` (Apple Silicon) targets. The first desktop UI increment is intentionally native SwiftUI rather than an iPad app running in a desktop window.

## DRIFT device licensing

The macOS client includes a Premium activation sheet backed by Keychain-stored anonymous Supabase authentication and a device-only installation UUID. It displays the generated DRIFT Device ID, produces a local QR code using Core Image, and refreshes the device-scoped entitlement. No hardware MAC address is collected. Set `DRIFT_SUPABASE_URL` and `DRIFT_SUPABASE_ANON_KEY` in the Xcode build environment and enable anonymous sign-ins in Supabase Auth.

## Not yet release-ready

Xtream Codes, XMLTV EPG, saved sources, secure credential storage, profile management/Kids Mode, playback track selection, advanced playback recovery, accessibility/localization, signed/notarized packaging and Intel/Apple Silicon device QA remain to be implemented and validated.
