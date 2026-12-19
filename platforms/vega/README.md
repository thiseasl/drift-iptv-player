# Fire TV Vega OS client foundation

This is a separate native React Native for Vega application for Fire TV devices running Vega OS. It does not reuse the Android APK; Vega OS is a separate runtime.

## DRIFT device activation

A Premium/Device panel is wired into the Vega client. Configure the public Supabase URL and anon key in `src/drift-config.ts`, enable anonymous sign-in in Supabase Auth, and the app can register a generated installation ID, display its backend-issued DRIFT Device ID, create a short-lived website activation link, and refresh the device-scoped entitlement. It does not read a hardware MAC address. The current Vega implementation uses app-private AsyncStorage for the anonymous auth refresh session; this is not a hardware-backed secure vault. Replace it with a validated Vega secure-storage adapter before production release. The activation QR is generated locally from the short-lived pairing URL using the vendored MIT-licensed QR encoder, so the token is not sent to an external QR service. The anonymous refresh session still uses app-private AsyncStorage rather than a hardware-backed secure vault; replace it with a validated Vega secure-storage adapter before production release.

## Current foundation

- React Native 0.83 with the Vega 2.0 runtime.
- Installation-bound DRIFT IDs use Vega Crypto's cryptographically secure random generator (UUIDv4); registration fails closed if the native RNG is unavailable. Amazon documents that this crypto API is not supported on the Vega Virtual Device, so secure-ID registration requires retail-device validation.
- M3U/M3U8 playlist URL setup with a 25 MB transfer ceiling and 30-second timeout, plus Xtream Codes live, VOD movie and series catalogue retrieval.
- Provider category mapping and navigation between Live TV, Movies and Series.
- Series episode listing with season/episode labels and native Vega playback URL construction.
- Reuse of the compiled TypeScript web TV core for M3U parsing and Xtream URL construction.
- Remote-focus channel list and search.
- Vega W3C Media Player integration using `VideoPlayer`, with direct URL-mode playback for supported progressive formats and a Shaka/MSE path for adaptive HLS/DASH manifests.
- Shared playback controls use the Vega media element for play/pause, 10-second seeking and elapsed/duration display where the stream exposes a seekable timeline.
- HLS manifest URLs ending in `.m3u8` and DASH manifest URLs ending in `.mpd` are routed to Amazon's Vega-patched Shaka Player 4.16.13. Extensionless provider URLs remain on direct URL mode until reliable manifest-type detection is available. HLS sequence mode is enabled for the current IPTV MPEG-TS path.
- Explicit lifecycle deinitialization when the app is backgrounded.
- Provider credentials are held in memory only; this foundation does not persist them.
- Source-scoped favourites, recently watched IDs and VOD/episode progress are stored with Amazon Vega AsyncStorage; only non-sensitive catalogue IDs and playback positions are persisted.
- Main and Kids Mode profiles separately scope favourites, recently watched IDs and resume progress. Kids Mode hides provider-labelled adult content in catalogues, series episodes and direct playback.

## Adaptive playback build

The Vega app builds Amazon's Shaka Player 4.16.13 integration from the official Amazon source package. The package is downloaded at build time (not committed to this repository), verified against its pinned SHA-256, patched against the matching upstream Shaka tag, and built into the generated `src/shakaplayer/dist` directory. Amazon's polyfills and wrapper source are staged under `src/polyfills` and `src/shakaplayer`; these generated files are git-ignored.

The build requires Git, Python 3, Java 21+, Node.js 22 and npm, plus network access to Amazon's package host and the upstream Shaka Git repository. Run:

```sh
npm run build:shaka
npm run typecheck
npm run test:adaptive-playback
npm run build:app
```

The `pretypecheck` and `prebuild:app` hooks prepare Shaka automatically. The adapter currently classifies manifests by `.m3u8` and `.mpd` URL suffixes; extensionless HLS/DASH endpoints are not automatically detected. CI compilation is not proof of working adaptive playback: real HLS/DASH streams still require a Vega Virtual Device or physical Fire TV Vega test.

## Build prerequisites

Install the official Vega SDK 2.0 and Vega CLI on a supported development host, then run:

```sh
vega project install --fix
npm install
vega project doctor
npm run typecheck
npm run build:app
```

The build produces architecture-specific `.vpkg` packages under `build/`. GitHub Actions also type-checks the React Native client and compiled shared-core integration; this does not replace a Vega SDK package build. A physical Fire TV Vega device or Vega Virtual Device is required for playback and remote-navigation validation.

## Remaining work

- Validate Shaka/MSE HLS/DASH playback and MPEG-TS sequence behavior on Vega Virtual Device and physical Fire TV Vega hardware.
- Protect Kids Mode with an actual parental lock; the current profile selector and content-label filtering are not a secure parental boundary.
- Validate profile-isolated persistent storage and resume behavior on physical Vega devices.
- Add playback track selection, captions/subtitles, recovery, diagnostics and capability-based codec selection.
- Complete secure source storage, lifecycle/resume tests, accessibility, localization, store assets, Appstore policy review and physical-device QA.
- Confirm OS 2.0 minimum support against the actual target device matrix.

A TypeScript check does not replace a Vega SDK build, VPKG install, device playback test or Appstore certification.
