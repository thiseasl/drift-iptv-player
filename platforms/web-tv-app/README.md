# DRIFT Web TV Client Foundation

This is the first browser-runtime application foundation for DRIFT. It is intended to evolve into separate packaged clients for platforms such as Samsung Tizen and LG webOS, with vendor-specific adapters added per target.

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
- Optional PWA manifest and app-shell service worker for compatible desktop browsers.
- The service worker caches only same-origin static shell assets; it never caches provider URLs, playlist/API responses or media streams.

## Important platform limitations

The Samsung Tizen widget manifest and AVPlay adapter are now present, but this is not yet a certified Tizen app. It still needs SDK packaging, certificate profiles, remote-key registration, device test coverage and store assets. The webOS app remains a browser-runtime foundation without its own manifest, media/lifecycle adapter or package.

Browser networking is subject to provider CORS policy. Many IPTV providers do not permit cross-origin playlist/API requests. Do not solve this by silently sending credentials through an unapproved third-party proxy. A platform-specific networking adapter or a separately designed, disclosed backend may be required.

The HTML video element does not support every IPTV format or codec. The Tizen adapter is not yet validated on physical Samsung hardware. webOS media APIs still need a dedicated adapter and device validation before either platform can be called supported.

Xtream live, movie and series catalogues are implemented, including episode browsing and playback URL construction. profiles, parental controls, and secure persistent credential storage are not implemented in this web client yet. Watch progress is stored locally per source using catalogue IDs; provider credentials and stream URLs are not persisted.

## Build

```sh
npm install
npm run build
```

The static output is written to `dist/`. The PWA shell is a foundation for a Windows WebView2/PWABuilder package, not a signed Microsoft Store application. Store-ready raster icons, Windows packaging, playback/device QA and Store certification remain. The GitHub Actions workflow type-checks
the TypeScript sources and builds this bundle on every relevant pull request. Packaging into Tizen `.wgt` or webOS `.ipk` files is a separate platform task requiring the corresponding vendor tooling, certificates and developer access.
