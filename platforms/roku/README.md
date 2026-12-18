# Roku client foundation

This is a native Roku SceneGraph / BrightScript client foundation. Roku is a separate application target and does not run the Android or web TV application.

## DRIFT device licensing

The Roku client now has a Premium/Device panel with a server-issued DRIFT Device ID and a local QR activation flow. It generates a random installation UUID with Roku's `roDeviceInfo.GetRandomUUID()` and stores the anonymous Supabase auth session encrypted with `roDeviceCrypto` using the device-scoped key. It never uses the Roku serial, advertising ID, MAC address or another hardware identifier as the licence key. Configure the Supabase URL and public anon key in `components/MainScene.brs` (`getDriftSupabaseConfig`) and enable anonymous Supabase sign-ins before testing. The QR component is vendored under `components/qrCode` with its MIT license and attribution to Paramount / Project Nayuki.

## Current functionality

- M3U/M3U8 URL entry using Roku's TextEditBox.
- Xtream Codes server, username and password entry, with the last successfully loaded source encrypted at rest using Roku's device-scoped roDeviceCrypto API.
- M3U playlist download in a SceneGraph Task using `roUrlTransfer`, HTTP response validation, UTF-8 BOM handling and EXT-M3U header validation.
- Optional XMLTV URL with Now/Next programme lookup, including timezone-offset parsing and a compact in-memory guide cache keyed by channel ID.
- Basic EXTINF, tvg-id, tvg-logo, group-title and EXTGRP parsing, including unique IDs for duplicate provider IDs.
- Xtream Live TV, Movies and Series catalogue retrieval, category mapping, and stream URL construction.
- Series detail navigation with season/episode listing through `get_series_info` and native Video playback for supported episode URLs.
- Remote-driven catalogue switching between Live TV, Movies and Series; Back returns from an episode list to its parent series catalogue.
- Provider category names are mapped into the native list metadata for each catalogue; empty provider category responses fall back to uncategorised entries.
- Xtream server URL validation rejects embedded user-info, query strings and fragments.
- Touch-free channel list navigation using the Roku remote.
- On-device catalogue search across item names and category names, plus a category substring filter for Live, Movies and Series.
- Persistent favourites scoped to each source using SHA-256 source keys, with one-time migration of legacy global favourites.
- Persistent recently watched history scoped to the active source, ordered by most recently started playback and capped at 50 content IDs; entries are recorded only after the Roku Video node enters its playing state.
- Source-scoped VOD/episode watch progress, saved from Video node position notifications and restored using Roku ContentNode `playStart`; completed items are removed from Continue Watching.
- Last successfully loaded M3U/Xtream source and optional XMLTV URL are encrypted before being written to the Roku registry; the user can explicitly forget the saved source. The app restores fields but does not auto-connect.
- Native SceneGraph Video node playback for HLS, MP4 and DASH URLs.
- Back key returns from playback to the channel list and cancels any pending retry.
- Playback errors receive at most two automatic retries with increasing delays; retries stop when the viewer exits playback.

## Limitations

This remains an early TV foundation. Multi-source management, profiles, parental controls, advanced player controls, audio/subtitle selection and broader device-specific format support are not implemented. Encrypted single-source persistence is implemented, but it still requires physical-device validation. Because the encryption key is device-scoped, users must re-enter source details after moving to another Roku device.

Direct MPEG-TS URLs are not treated as HLS automatically. Unsupported formats are surfaced rather than falsely claiming playback support. No Roku device testing or Streaming Store certification is claimed.

## Build and validate

```sh
npm install
npm run build
```

The BrighterScript compiler checks BrightScript syntax and SceneGraph XML and stages a package under `out/`. The GitHub Actions workflow runs this build for pull requests and main-branch changes. Sideloading, physical-device playback, icon/splash artwork, channel packaging and Roku certification require the Roku developer tools and a Roku device/account.

This project uses classic SceneGraph/BrightScript, not the RSG 2.0 public beta, because Roku's current beta documentation states that apps built with that beta cannot be published to the Streaming Store during the beta. It also avoids SGDEX, whose support is scheduled to end in January 2027.
