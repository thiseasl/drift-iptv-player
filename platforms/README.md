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
| `vidaa/` | Hisense VIDAA hosted HTML5 deployment target |
| `whale/` | Whale TV hosted HTML5 deployment target |
| `titan/` | Titan OS hosted HTML5 deployment target |
| `web-tv-app/` | Shared browser-runtime TV app |
| `web-tv-core/` | TypeScript provider, playlist, and content primitives |

The hosted VIDAA, Whale TV and Titan OS targets reuse the browser-runtime TV
client. Their staging folders are deployment bundles, not vendor-signed
packages. Each vendor's partner onboarding, runtime validation and store review
remain separate release gates.

`ios/` contains the iOS app and XcodeGen project used to build both iOS and
tvOS. The tvOS-specific Swift sources are kept separately in `tvos/`; XcodeGen
includes those sources in the Apple TV target.

The Gradle root, `shared-core/`, and Supabase backend remain outside this tree:
they are shared infrastructure, not standalone platform clients.
