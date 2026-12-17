# Whale TV client

DRIFT targets Whale TV / Whale OS as a hosted HTML5 application using the shared browser-runtime TV client. Whale's developer material describes TV Store applications as web pages; there is no invented local package manifest in this directory.

## Build and stage

From `platforms/web-tv-app`:

```sh
npm ci
npm run stage:whale
```

The generated `platforms/whale/package/` directory contains the static web app and `deployment.json`. Host the bundle at an HTTPS URL and submit that URL and required artwork/metadata through the Whale TV Developer Portal.

## Runtime integration

- The shared app provides M3U/M3U8 and Xtream Live/Movies/Series catalogues, XMLTV Now/Next, search, category filtering, favourites, recently watched, Continue Watching and browser HTML media playback.
- The UI uses standard DOM keyboard events for directional focus and transport keys. Whale OS versions differ in Chromium generation and key behavior; validate the actual model's user agent and remote events before enabling a public listing.
- The Whale Player SDK is an advertising/content-partner SDK and is not a general-purpose IPTV media engine. DRIFT does not load it or invent partner IDs.
- Browser codec support, HLS/DASH behavior, provider CORS and app lifecycle remain device-dependent.

## Validation still required

Whale partner portal access, supported OS/model matrix, remote key QA, playback and long-session tests, memory profiling, store review and certification. The staging build does not produce a signed native package.

References: [Whale TV Developer Portal](https://developer.whaletv.com/) · [Application guidelines](https://developer.whaletv.com/partnerportal/Design/index.jhtml)
