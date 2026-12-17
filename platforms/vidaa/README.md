# Hisense VIDAA TV client

DRIFT uses the shared browser-runtime TV application as a hosted HTML5 app on VIDAA. The bundle is generated from `platforms/web-tv-app`; this directory contains VIDAA-specific deployment guidance, not a native binary or an official VIDAA manifest.

## Build and stage

From `platforms/web-tv-app`:

```sh
npm ci
npm run stage:vidaa
```

The generated `platforms/vidaa/package/` directory contains the static application and `deployment.json`. Upload the contents to an HTTPS origin approved for the VIDAA partner listing, then register that hosted URL through VIDAA's partner process.

## Runtime and release constraints

- VIDAA's documented hosted-app model runs HTML5/JavaScript from a remote URL. Keep the app lightweight and avoid relying on modern browser APIs until verified against the target model's Chromium version.
- The common client supplies M3U/M3U8 and Xtream catalogue flows, XMLTV Now/Next, search, categories, favourites, history, Continue Watching, browser playback and standard keyboard/remote focus navigation.
- Playback is limited to codecs/protocols supported by the particular VIDAA media runtime. No VIDAA-native player adapter is claimed in this foundation.
- Provider CORS/network policy, secure credential handling, remote Back behavior and media lifecycle must be verified on each supported firmware family.
- Hosted app onboarding and store publication require VIDAA partner approval. The public development guide is not a substitute for partner-provided current SDK/API documentation.

## Validation still required

VIDAA partner access, model/firmware matrix, physical-device playback, remote-control QA, performance/memory profiling, privacy review and store approval. A successful static bundle build is not device certification.

References: [VIDAA Partners](https://www.vidaa.com/partners/) · [VIDAA Web App Development Guide](https://www.vidaa.com/wp-content/uploads/2020/12/WebApp_Development_Guide_for_VIDAA.pdf)
