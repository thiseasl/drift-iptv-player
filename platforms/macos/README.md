# Native macOS Client

DRIFT for macOS is a native SwiftUI desktop client using AVKit/AVPlayer.

## Current foundation

- Remote M3U URL loading and local M3U file import.
- Xtream Codes authentication and live catalogue loading.
- XMLTV EPG parsing for channels returned by the Xtream provider.
- Channel search, category filtering, favourites, recently watched, Continue Watching and playback resume.
- Provider requests use ephemeral URL sessions and reject credentials embedded in server URLs.

## Build

The XCTest target imports the application module (`DRIFT`) while the Xcode project/scheme is named `DRIFTmacOS`.

Requires macOS 14+, Xcode and XcodeGen.

```sh
brew install xcodegen
xcodegen generate --spec platforms/macos/project.yml --project platforms/macos
xcodebuild -project platforms/macos/DRIFTmacOS.xcodeproj -scheme DRIFTmacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

The shared Kotlin module declares macOS Intel (`macosX64`) and Apple Silicon (`macosArm64`) targets. The desktop UI is native SwiftUI rather than an iPad app running in a desktop window.

## Remaining release gates

Xtream Movies/Series catalogues and episode browsing, multi-source management, Keychain-backed credential persistence, profile management/Kids Mode, audio/subtitle selection, advanced playback recovery, bounded streaming XMLTV downloads, accessibility/localization, signed/notarized packaging and Intel/Apple Silicon device QA remain outstanding.
