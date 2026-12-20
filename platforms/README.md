# Platform applications

Platform-specific apps, clients, and packaging projects live here. Shared build
configuration and cross-platform domain libraries remain at the repository root.

| Directory | Platform |
|---|---|
| `android/` | Android TV and mobile |
| `ios/` | iPhone/iPad app and the shared XcodeGen project |
| `tvos/` | Apple TV SwiftUI app source |
| `macos/` | macOS SwiftUI desktop app |
| `windows/` | Windows WinUI 3/WebView2 desktop app |
| `roku/` | Roku SceneGraph/BrightScript |
| `vega/` | Fire TV Vega OS |
| `tizen/` | Samsung Tizen packaging and metadata |
| `webos/` | LG webOS packaging and metadata |
| `vidaa/` | Hisense VIDAA TV-runtime app bundle |
| `whale/` | Whale TV TV-runtime app bundle |
| `titan/` | Titan OS TV-runtime app bundle |
| `web-tv-app/` | Packaged Tizen/webOS/VIDAA/Whale/Titan runtime and Windows shell bundle |
| `web-tv-core/` | TypeScript provider, playlist, and content primitives |

DRIFT playback is available only as an installed app. There is no browser
player and no hosted HTML5 website player.

`ios/` contains the iOS app and XcodeGen project used to build both iOS and
tvOS. The tvOS-specific Swift sources are kept separately in `tvos/`; XcodeGen
includes those sources in the Apple TV target.

The Gradle root, `shared-core/`, and Supabase backend remain outside this tree:
they are shared infrastructure, not standalone platform clients.
