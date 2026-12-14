# Windows client foundation

The first Windows distribution candidate is the browser-runtime DRIFT client packaged as a Progressive Web App or a WebView2-backed Windows application.

## Current foundation

- Shared TypeScript web TV domain and UI.
- PWA manifest with standalone display mode.
- Static app-shell service worker that deliberately excludes provider URLs, API responses, playlist data and media streams from caching.
- Vite static bundle output.

## Remaining work

- Decide between PWABuilder/MSIX and a native WinUI 3 + WebView2 wrapper.
- Add Microsoft Store-compliant raster icon assets, screenshots, package identity and signing.
- Validate keyboard/controller navigation, window resizing, audio/subtitle support and supported codecs on Windows hardware.
- Add platform-specific secure storage if credentials are ever persisted.
- Complete privacy, Store policy, certification and physical-device QA.

The current web app foundation is not a signed Windows package and is not ready for Microsoft Store submission.
