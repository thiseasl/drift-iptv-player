# Native macOS Client

DRIFT for macOS is a native SwiftUI desktop application using AVKit/AVPlayer. It supports remote M3U URL loading, local M3U file import, channel search, category and library filtering, profile-scoped favourites/recent history/Continue Watching, native resume and native video playback.

## Build

Requires macOS 14+, Xcode and XcodeGen.

```sh
brew install xcodegen
xcodegen generate --spec macOS/project.yml --project macOS
xcodebuild -project macOS/DRIFTmacOS.xcodeproj -scheme DRIFTmacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
```

The shared Kotlin module now declares both `macosX64` (Intel) and `macosArm64` (Apple Silicon) targets. The first desktop UI increment is intentionally native SwiftUI rather than an iPad app running in a desktop window.

## Not yet release-ready

Xtream Codes, XMLTV EPG, saved sources, secure credential storage, profiles/Kids Mode, favourites, Continue Watching, playback track selection, advanced playback recovery, accessibility/localization, signed/notarized packaging and Intel/Apple Silicon device QA remain to be implemented and validated.
