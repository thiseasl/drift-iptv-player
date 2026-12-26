# Native macOS Client

DRIFT for macOS is a native SwiftUI desktop client using AVKit/AVPlayer. It supports remote and local M3U/M3U8 imports, Xtream Codes Live TV, Movies and Series, episode selection, XMLTV Now/Next from the provider or a playlist guide URL, category filtering, favourites, recently watched, Continue Watching and playback resume for movies and episodes. Library state is stored by profile key, with up to eight profiles (24-character names), profile creation/renaming/deletion and switching exposed in the UI, with profile-scoped Kids Mode filtering for provider-labelled adult content. Kids Mode filters provider-labelled adult content. A 6–12 digit PIN is stored in the macOS Keychain and required to disable Kids Mode; the PIN is device-only and available while unlocked. Provider source details (including Xtream credentials) are stored in the macOS Keychain. Playback includes audio/subtitle track selection, Fit/Fill aspect controls, fullscreen, and up to three bounded retries for transient stalls/network failures. The Kids Mode PIN is stored as a hash in the Keychain.

## Build

Requires macOS 14+, Xcode and XcodeGen.

```sh
brew install xcodegen
xcodegen generate --spec platforms/macos/project.yml --project platforms/macos
xcodebuild -project platforms/macos/DRIFTmacOS.xcodeproj -scheme DRIFTmacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

The shared Kotlin module now declares both `macosX64` (Intel) and `macosArm64` (Apple Silicon) targets. The first desktop UI increment is intentionally native SwiftUI rather than an iPad app running in a desktop window.

## DRIFT device licensing

The macOS client includes a Premium activation sheet backed by Keychain-stored anonymous Supabase authentication and a device-only installation UUID. It displays the generated DRIFT Device ID, produces a local QR code using Core Image, and refreshes the device-scoped entitlement. Setup, the home footer, and Information also show a MAC address: the primary interface MAC when macOS provides it, otherwise a stable Keychain-persisted app MAC derived once from the Device ID. Set `DRIFT_SUPABASE_URL` and `DRIFT_SUPABASE_ANON_KEY` in the Xcode build environment and enable anonymous sign-ins in Supabase Auth.

## Not yet release-ready

Remote M3U and Xtream sources can be restored from Keychain; PIN-protected parental controls, accessibility/localization, signed/notarized packaging and Intel/Apple Silicon device QA remain to be implemented and validated. Local M3U file access is remembered using a security-scoped bookmark in UserDefaults; the playlist contents are re-read from the selected file on launch, and users can revoke the saved bookmark from the source panel. Sandbox entitlement and relaunch behavior still require macOS build/device validation. Audio/subtitle menus and Fit/Fill controls are implemented but still require media/provider validation. A successful macOS test run validates the parser, Xtream mapping and library store. It does not certify playback on physical hardware.
