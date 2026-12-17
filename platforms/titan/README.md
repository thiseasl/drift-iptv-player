# Titan OS TV client

DRIFT targets Titan OS as a hosted HTML5 application using the shared browser-runtime TV client. Titan OS distribution is partner-portal and QA driven; this repository does not pretend a static folder is an installable signed package.

## Build and stage

From `platforms/web-tv-app`:

```sh
npm ci
npm run stage:titan
```

The generated `platforms/titan/package/` directory contains the static web app and `deployment.json`. Deploy the bundle to an HTTPS origin and submit the test URL, assets and application information through the Titan OS Partner Portal.

## Runtime integration

- Shared functionality includes M3U/M3U8 and Xtream Live/Movies/Series catalogues, XMLTV Now/Next, search, category filtering, favourites, recently watched, Continue Watching and browser HTML media playback.
- The app uses standard HTML5/DOM remote-key handling. Titan SDK key codes, device information and app-control APIs must be integrated against the current partner documentation once partner access is available; no undocumented global APIs are called.
- Supported codecs, HLS/DASH playback, Chromium versions and lifecycle behavior vary by TV model/year. Browser playback is a baseline, not a guarantee of stream compatibility.
- Do not persist IPTV credentials or stream URLs in browser storage.

## Validation still required

Titan partner access and current SDK documentation, model/firmware matrix, remote-key and lifecycle integration, physical-device playback, performance profiling, QA and commercial/store approval.

References: [Titan OS Partner Portal](https://www.titanos.tv/partner-portal)
