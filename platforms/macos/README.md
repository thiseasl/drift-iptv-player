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

## Not yet release-ready

Xtream Codes, XMLTV EPG, saved sources, secure credential storage, profile management/Kids Mode, playback track selection, advanced playback recovery, accessibility/localization, signed/notarized packaging and Intel/Apple Silicon device QA remain to be implemented and validated.
