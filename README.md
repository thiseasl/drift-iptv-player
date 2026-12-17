# DRIFT IPTV PLAYER

A branded IPTV player with a native Android TV client and an initial
touch-first Android phone/tablet variant, built in Kotlin with Jetpack Compose
and Media3/ExoPlayer. DRIFT plays live channels, movies and
series from **M3U** playlists and **Xtream Codes** providers, with a
remote-friendly UI, optional EPG, and optional TMDB metadata enrichment.

The Android TV client is the established Android implementation. A touch-first Android mobile variant now exists with M3U/Xtream setup, local playlist import, live/VOD/series browsing and playback. It remains a foundation rather than a release-ready mobile experience. The
planned portfolio also includes native iOS/iPadOS, tvOS and macOS clients (Intel
and Apple Silicon), Android-based Fire TV, Fire TV Vega OS, Samsung Tizen, LG
webOS, Roku, Hisense VIDAA, Windows (Microsoft Store), Whale TV and Titan OS. See the
[platform readiness matrix](docs/platform-readiness.md) for implementation
status and the remaining device, packaging, certification and store gates.
The parallel TV delivery sequence and platform-specific completion gates are in the
[TV platform workstream](docs/tv-platform-parallel-workstream.md).
The approved eight-platform TV scope and acceptance criteria are in the
[Phase 3 TV platform scope](docs/phase-3-tv-platform-scope.md).

> **Disclaimers.** DRIFT is an independent media player. It ships
> no channels, no streams and no credentials. You are responsible for the
> legality of the sources you connect to it. Piracy is not supported.

## Pricing

DRIFT's approved launch pricing is a 7-day free trial (€0), €9.99/year Premium, or €24.99 lifetime Premium. See [billing and entitlement rules](docs/billing-and-entitlements.md) for trial, storefront, verification and cross-platform requirements.

This project includes code distributed under the Apache License 2.0. See
[LICENSE](LICENSE) for the applicable license and retained notices.

## Features

### Sources
- **M3U / M3U8** playlists (extended format with `tvg-*` and `group-title`).
- **Xtream Codes** accounts (live, VOD, series) via a typed Retrofit client.
- Unified `Channel` model (`TV`, `MOVIE`, `SERIES`) so the rest of the app
  doesn't care where the data came from.
- Local Room cache with ETag / Last-Modified awareness — refreshes fire only
  when the upstream playlist actually changed.
- Manual refresh and optional scheduled nightly refresh via WorkManager.

### Live TV
- Category rails and an "All channels" grid.
- D-pad navigation, Play/Pause, Channel Up/Down, numeric channel entry.
- Audio track and subtitle selection, with adjustable subtitle delay.
- Stream stats overlay (resolution, bitrate, codec, buffer, dropped frames).
- Now/Next from XMLTV EPG when the provider exposes it.

### Movies & Series (VOD)
- Dedicated detail screens for movies and for series (seasons → episodes).
- Resume playback per profile, with a "Continue watching" rail on the home
  screen.
- "My list" favourites and a "Related" rail on detail pages.
- Recent-search history and on-screen voice input (where the device supports
  it).

### Profiles
- Multiple user profiles, each with its own favourites, watch progress and
  recent searches. A `default` profile is seeded so single-user setups need no
  configuration.

### TMDB enrichment (optional)
- Posters, overviews, popularity ranking and a "Popular now" rail.
- Entirely optional — without a TMDB token the feature silently disables and
  the rest of the app keeps working.

### Player
- Media3 / ExoPlayer with HLS, DASH and progressive TS support.
- Adaptive playback with explicit audio-capability detection for the set-top
  box's HDMI audio path.
- Configurable aspect ratio (Fit / Fill / Zoom).
- Remote-friendly overlay panels for audio, subtitles and info, all reachable
  through the coloured remote buttons.

## Requirements

| | |
|---|---|
| Device | Android TV 10+ (API 29) or Android phone/tablet (API 29+) |
| JDK to build | 17 or 21 |
| An IPTV source | An M3U URL **or** Xtream Codes credentials |
| TMDB token | Optional — only for posters & metadata |

## Building

Copy `local.properties.example` to `local.properties` and point `sdk.dir` at
your Android SDK (the file is git-ignored and is not committed). Then:

```sh
export JAVA_HOME=$(/usr/libexec/java_home -v 21)
./gradlew assembleTvDebug
./gradlew assembleMobileDebug
# Or build both Android variants:
./gradlew assembleDebug
# TV APK: app/build/outputs/apk/tv/debug/app-tv-debug.apk
# Mobile APK: app/build/outputs/apk/mobile/debug/app-mobile-debug.apk
```

Run the unit tests:

```sh
./gradlew test
./gradlew :shared-core:jvmTest
```

### Kotlin Multiplatform core pilot

The `:shared-core` module is an incremental architecture pilot. It currently
contains the platform-neutral `Channel` / `ContentType` model, M3U/M3U8
parser, and Xtream category-prefix filtering logic. The Android app consumes these classes from the shared module without
changing their package names, keeping existing call sites and Room mapping
code compatible.

The pilot configures Android, JVM, iOS device, and iOS simulator targets.
The Apple targets expose a static `DriftShared` framework consumed by the
initial native SwiftUI client under `iosApp/`. The JVM target is used to execute common tests in Linux CI; it is
not a commitment to a JVM-based client. It does **not** mean that Roku, Tizen, webOS, VIDAA,
Whale TV, Titan OS, or Fire TV Vega can consume the same module directly.

A native Roku SceneGraph/BrightScript client supports M3U/Xtream Live,
Movies and Series catalogues, series episode browsing, XMLTV Now/Next, search
and category filtering, persistent favourites and recently watched history,
encrypted single-source persistence, source-scoped VOD/episode watch progress
and Continue Watching/resume, bounded playback retries and native Video
playback. Roku compiler CI passes; multi-source management, profiles, parental
controls, advanced player controls, audio/subtitle selection, physical-device QA
and certification remain.

A separate React Native client targets Fire TV Vega OS (not Android-based Fire TV).
It supports M3U/Xtream Live, Movies and Series catalogues, XMLTV Now/Next,
source-scoped favourites, recently watched and Continue Watching/resume for
VOD/episodes, plus native play/pause and bounded seek controls. Vega TypeScript
CI passes; adaptive HLS/DASH playback, secure source credential storage,
profiles/Kids Mode, audio/subtitle selection, SDK packaging and physical-device
QA remain.

The TypeScript web TV core is a tested domain package for M3U parsing,
category filtering and Xtream URL construction. An initial browser-runtime TV client now supports M3U/Xtream live catalogue
loading, search, categories, browser playback and keyboard/remote focus
navigation. It includes a Samsung Tizen AVPlay adapter, a Tizen widget manifest,
webOS app metadata and automated Tizen/webOS staging. It is not yet signed or
certified; physical-device QA, vendor certification and store release remain.

The native iOS/iPadOS client supports M3U and Xtream catalogues, local
M3U/M3U8 file import, XMLTV EPG, Keychain credential storage, profiles and Kids
Mode, favourites, Continue Watching, watch progress, and AVPlayer transport,
track, speed, aspect and recovery controls. Profile-scoped Recently Watched is
being validated in PR #195. The iOS Simulator workflow builds and tests the
native app; physical-device and provider QA remain.

The separate Apple TV/tvOS client now supports M3U, XMLTV Now/Next, search and
category filtering, Keychain playlist/guide URL storage, favourites, Recently
Watched and Continue Watching/resume. Xtream, profiles, Kids Mode, audio/subtitle
UI and adaptive recovery remain outstanding.

The Android TV and mobile clients are separate product flavors. The TV flavor retains its Leanback launcher and landscape behavior; the mobile flavor has a standard phone/tablet launcher and touch-first catalogue. See [Android mobile readiness](docs/android-mobile-readiness.md) for the remaining release gates.

This is deliberately a small proof of concept. Xtream networking, Android
Room entities, XMLTV streaming, Android Keystore, Media3 playback, Compose UI,
and WorkManager remain in the Android application until their own boundaries
and platform equivalents are designed and tested. Do not expand the shared
module by moving Android-dependent code into `commonMain`.

### TMDB token (optional)

To enable poster and metadata enrichment in a developer build, get a TMDB **v4 API Read Access
Token** from <https://www.themoviedb.org/settings/api> and add it to
`local.properties` (git-ignored). **The token is embedded in the APK through BuildConfig and can be extracted.** Do not treat it as a secret or use a privileged token in a distributed client. A production release should call TMDB through a controlled backend/proxy or use a token explicitly intended for public client distribution:

```
TMDB_BEARER_TOKEN=eyJhbGciOi...
```

Without a token the app behaves identically except TMDB-powered rails and
artwork are hidden.

## Installing on an Android TV device

1. Enable **Developer options** on the TV (Settings → Device Preferences →
   About → tap Build seven times) and turn on **ADB debugging** under
   Developer options.
2. Note the device IP (Settings → Network).
3. From your dev machine:

   ```sh
   adb connect <tv-ip>:5555
   adb install -r app/build/outputs/apk/debug/app-debug.apk
   adb shell am start -n com.drift.iptvplayer/.MainActivity
   ```

## First run

On first launch a welcome wizard asks you to pick M3U or Xtream and enter
your source details. The channel list is fetched, cached locally, and from
then on the app opens directly to the home screen.

Useful tips:

- A USB keyboard paired to the TV saves a lot of D-pad typing when entering
  URLs or credentials.
- On-screen text fields also accept `adb shell input text "..."` from a
  connected dev machine.
- Additional profiles can be created under Settings → Profiles.

## Tech stack

- **Kotlin** + **Coroutines** / **Flow**
- **Kotlin Multiplatform pilot** for portable domain models and M3U parsing
- **Jetpack Compose** + **Compose for TV** (`androidx.tv.foundation`,
  `androidx.tv.material`)
- **Media3 / ExoPlayer** (HLS, DASH, TS)
- **Room** for the catalogue and watch-progress cache
- **Retrofit** + **kotlinx.serialization** for Xtream and TMDB APIs
- **OkHttp** (shared across Retrofit and Coil)
- **WorkManager** for the scheduled refresh
- **DataStore (Preferences)** for settings
- **Coil** for image loading

The Android mobile flavor now supports local M3U/M3U8 imports, up to three saved playlists, and profile creation/rename/deletion with kids profiles, profile-scoped favourites and watch progress. These mobile features are merged; physical-device and release QA remain. See the [platform readiness matrix](docs/platform-readiness.md) for current release gates.

The Android app intentionally avoids dependency-injection frameworks —
`IptvApp` doubles as a small service locator.

## Project structure

```
iosApp/
  project.yml                   XcodeGen project definition
  Sources/                      Native SwiftUI app, Keychain and AVPlayer UI

platforms/
  web-tv-core/                  TypeScript parser, category filter and Xtream URL builders
                               for separate web-runtime TV clients

shared-core/
  src/commonMain/
    .../data/Channel.kt          Portable TV / MOVIE / SERIES model
    .../data/m3u/M3uParser.kt    Platform-neutral M3U / M3U8 parser
    .../data/xtream/CategoryFilter.kt  Shared Xtream category-prefix rules
  src/commonTest/
    .../data/m3u/                Shared parser conformance tests
    .../data/xtream/             Shared category-filter tests

app/src/main/java/com/drift/iptvplayer/
  IptvApp.kt                    Application class: service locator, Coil
                                config, refresh scheduler wiring
  MainActivity.kt               Android TV Compose root + route host
  mobile/
    MobileActivity.kt            Touch-first phone/tablet source + catalogue UI
  player/
    PlayerActivity.kt           ExoPlayer + PlayerView, D-pad key handling,
                                resume persistence
    PlayerScreen.kt             Compose layer around PlayerView
  data/
    xtream/                     Retrofit API + DTOs (live, VOD, series)
    epg/XmltvParser.kt          Android XMLTV parser for now/next
    tmdb/                       TMDB API client, matchers, popular repo
    remote/HttpClient.kt        Android OkHttp + Retrofit setup
    db/                         Room entities, DAOs, mappers
    settings/                   Android DataStore + Keystore storage
    repo/                       PlaylistRepository abstraction,
                                refresh use case, scheduler and WorkManager
                                worker
  ui/
    theme/                      Compose theme
    splash/                     Splash screen
    wizard/                     First-run welcome flow
    settings/                   Settings screen + VM
    profiles/                   Profiles screen + VM
    channels/                   Home screen: rails, search, favourites
    detail/                      Movie detail screen + VM
    seriesdetail/               Series detail screen + VM
```

Android unit tests live under `app/src/test/`; shared parser tests live under
`shared-core/src/commonTest/`. The existing Android parser regression tests
remain in place to verify that the application consumes the extracted module.

## Known limitations

- **Android mobile is an initial foundation, not feature parity.** The mobile
  variant supports M3U URL, local M3U/M3U8 and Xtream setup; saved playlists;
  live TV, movie and series catalogues; series seasons/episodes; profile-scoped
  favourites and Continue Watching; cached EPG now/next; and touch-first
  playback controls. Adaptive tablet refinement, accessibility review,
  broader automated journey coverage and physical-device QA remain outstanding.
- **Text entry on a remote is painful.** Use a USB keyboard or
  `adb shell input text`. A leanback-friendly input dialog is not yet
  implemented.
- **Cleartext HTTP is enabled app-wide** because some IPTV providers still
  serve plain HTTP. This means credentials and streams sent to an HTTP provider
  can be observed or modified by someone on the network. Prefer HTTPS providers.
  See [network_security_config.xml](app/src/main/res/xml/network_security_config.xml).
- **Local source credentials and the parental PIN are encrypted at rest** using
  an AES-GCM key held in Android Keystore. This protects local DataStore contents,
  but cannot protect credentials while they are sent to an HTTP provider.
- **Compose for TV is on `1.0.0-alpha10`.** A known focus-search crash inside
  the episode list is swallowed in `MainActivity.dispatchKeyEvent`; it
  goes away when the Compose BOM can be bumped.
- **TMDB matching is best-effort** based on title and year; uncommon
  releases may stay without artwork.
- **No DRM, no catch-up, no PVR, no Chromecast.** These are deliberately out
  of scope.

## Contributing

Issues and pull requests are welcome. Because this started as a personal
project:

- Keep dependencies light — the service-locator approach is intentional.
- Prefer small, focused PRs with a short description of the user-visible
  behaviour.
- Changes that touch the player or the catalogue refresh logic should be
  tested on real hardware; the emulator does not faithfully reproduce
  Android TV's D-pad focus or HDMI audio behaviour.
- New shared parser logic should ship with common tests; see
  `shared-core/src/commonTest/...` for the shared test style.

## Acknowledgements

- [Media3 / ExoPlayer](https://developer.android.com/media/media3) for the
  playback stack.
- [The Movie Database (TMDB)](https://www.themoviedb.org/) for metadata and
  artwork — used under their API terms of use. This product uses the TMDB
  API but is not endorsed or certified by TMDB.
- The Android TV and Compose for TV teams for the underlying UI primitives.

## License

Licensed under the [Apache License 2.0](LICENSE). You may use, modify and
distribute this code within the terms of that license.
