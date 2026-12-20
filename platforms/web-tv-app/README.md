# DRIFT packaged TV runtime

This folder builds the packaged Samsung Tizen and LG webOS clients, the VIDAA, Whale TV and Titan OS TV-runtime bundles, and the UI bundle hosted only inside the Windows native WebView2 shell. It is not a website player and it must not run in Chrome, Safari, Edge, Firefox or any other browser.

## DRIFT device licensing

The web TV client includes a device/Premium panel. Before deployment, replace the placeholder values in `public/drift-config.js` with the Supabase project URL and public anon key. Anonymous sign-in must be enabled in Supabase Auth. The client stores an app-generated installation UUID and anonymous refresh session in browser storage, registers the installation, displays its DRIFT Device ID, and can create a short-lived activation link. It never reads or sends a hardware MAC address. The activation link is currently the universal fallback; a QR encoder and physical-TV validation remain release work.

## Current functionality

- M3U/M3U8 playlist URL setup.
- Xtream Codes live-channel, VOD movie and series catalogue retrieval, including category mapping, movie playback URL construction, season/episode listing and series episode playback URL construction.
- M3U parsing, Xtream URL construction and category/domain logic imported from `../web-tv-core`.
- Channel search and category filtering.
- Optional XMLTV guide import with timezone-aware Now/Next programme matching against M3U `tvg-id` or Xtream EPG channel IDs.
- Source-scoped persistent favourites and recently watched history (IDs only; provider credentials and stream URLs are not written to browser storage).
- Source-scoped Continue Watching for VOD and episodes, with periodic progress persistence and resume through browser seeking or Samsung AVPlay seeking; live TV is excluded from resume progress.
- Browser HTML video playback for streams supported by the device media engine.
- Browser audio and subtitle track selection when the runtime exposes `audioTracks` and `textTracks`; unsupported track APIs are reported as unavailable rather than simulated.
- Samsung Tizen AVPlay adapter with native TV media API detection, asynchronous preparation, event/error callbacks, and the platform's fixed 1920×1080 display coordinate handling.
- Tizen widget manifest and webOS app metadata.
- Automated staging scripts for Tizen and webOS package folders, validated in CI.
- Keyboard/remote directional focus movement and Escape/Back handling.
- Provider credentials stay in memory only and are not written to browser storage.
- Runtime host gate: the player starts only inside Tizen, webOS, VIDAA, Whale TV, Titan OS, or the Windows `drift.local` WebView2 shell. Any browser visit shows that DRIFT does not run in a web browser.
- Tizen licensing sessions and Xtream passwords are stored with Tizen Key Manager when that API is present.

## Important platform limitations

The Samsung Tizen widget manifest and AVPlay adapter are present, but this is not yet a certified Tizen app. The webOS package uses a dedicated HTML-video adapter and still needs physical-TV validation. Neither package runs as a website or desktop browser player.

Browser networking is subject to provider CORS policy. Many IPTV providers do not permit cross-origin playlist/API requests. Do not solve this by silently sending credentials through an unapproved third-party proxy. A platform-specific networking adapter or a separately designed, disclosed backend may be required.

The HTML video element does not support every IPTV format or codec. The Tizen adapter is not yet validated on physical Samsung hardware. webOS media APIs still need a dedicated adapter and device validation before either platform can be called supported.

Xtream live, movie and series catalogues are implemented, including episode browsing and playback URL construction. Users can create, rename, delete and switch up to eight named profiles with 24-character names. Any profile can enable Kids Mode, which hides provider-labelled adult content; leaving or disabling Kids Mode requires a 6–12 digit salted PIN. Provider credentials stay in memory for browser and TV runtimes. Watch progress is stored locally per source and profile using catalogue IDs.

## Build

```sh
npm install
npm run build
```

The static output is written to `dist/` for packaging into Tizen, webOS and the Windows native shell. Opening `dist/` in a browser shows that DRIFT is available only as an installed app. Unsigned `.wgt` and `.ipk` archives can be produced locally; signing, store certification and physical-device QA remain separate release gates.
