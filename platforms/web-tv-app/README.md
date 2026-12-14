# DRIFT Web TV Client Foundation

This is the first browser-runtime application foundation for DRIFT. It is intended to evolve into separate packaged clients for platforms such as Samsung Tizen and LG webOS, with vendor-specific adapters added per target.

## Current functionality

- M3U/M3U8 playlist URL setup.
- Xtream Codes live-channel retrieval.
- M3U parsing, Xtream URL construction and category/domain logic imported from `../web-tv-core`.
- Channel search and category filtering.
- Basic HTML video playback for streams supported by the device browser/media engine.
- Keyboard/remote directional focus movement and Escape/Back handling.
- Provider credentials stay in memory only and are not written to browser storage.

## Important platform limitations

This is not yet a certified Tizen or webOS app. It has no vendor manifests, signing profiles, packaging, store assets, device test suite, or platform-native media adapters.

Browser networking is subject to provider CORS policy. Many IPTV providers do not permit cross-origin playlist/API requests. Do not solve this by silently sending credentials through an unapproved third-party proxy. A platform-specific networking adapter or a separately designed, disclosed backend may be required.

The HTML video element does not support every IPTV format or codec. Tizen AVPlay and webOS media APIs need dedicated adapters and device validation before those platforms can be called supported.

Xtream currently loads live channels only. Movie/series catalogues, EPG, profiles, favourites, watch progress, parental controls, advanced playback controls and secure persistent credential storage are not implemented in this web client yet.

## Build

```sh
npm install
npm run build
```

The static output is written to `dist/`. The GitHub Actions workflow type-checks
the TypeScript sources and builds this bundle on every relevant pull request. Packaging into Tizen `.wgt` or webOS `.ipk` files is a separate platform task requiring the corresponding vendor tooling, certificates and developer access.
