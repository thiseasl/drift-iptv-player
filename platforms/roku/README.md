# Roku client foundation

This is a native Roku SceneGraph / BrightScript client foundation. Roku is a separate application target and does not run the Android or web TV application.

## Current functionality

- M3U/M3U8 URL entry using Roku's TextEditBox.
- Playlist download in a SceneGraph Task using `roUrlTransfer`.
- Basic EXTINF, tvg-id, tvg-logo, group-title and EXTGRP parsing.
- Touch-free channel list navigation using the Roku remote.
- Native SceneGraph Video node playback for HLS, MP4 and DASH URLs.
- Back key returns from playback to the channel list.

## Limitations

This is an early M3U-only foundation. Xtream Codes, VOD/series details, EPG, profiles, favourites, watch progress, parental controls, secure persistent credential storage, advanced player controls, audio/subtitle selection and device-specific format support are not implemented.

Direct MPEG-TS URLs are not treated as HLS automatically. Unsupported formats are surfaced rather than falsely claiming playback support. No Roku device testing or Streaming Store certification is claimed.

## Build and validate

```sh
npm install
npm run build
```

The BrighterScript compiler checks BrightScript syntax and SceneGraph XML and stages a package under `out/`. The GitHub Actions workflow runs this build for pull requests and main-branch changes. Sideloading, physical-device playback, icon/splash artwork, channel packaging and Roku certification require the Roku developer tools and a Roku device/account.

This project uses classic SceneGraph/BrightScript, not the RSG 2.0 public beta, because Roku's current beta documentation states that apps built with that beta cannot be published to the Streaming Store during the beta. It also avoids SGDEX, whose support is scheduled to end in January 2027.
