# Windows client foundation

DRIFT for Windows is a native WinUI 3 shell hosting the shared browser-runtime TV
application through Microsoft Edge WebView2. The shell is intended for Microsoft
Store/MSIX distribution and provides a proper desktop window, keyboard behavior
and offline-safe application startup.

## Current foundation

- Shared TypeScript web TV domain and UI.
- Native WinUI 3/WebView2 project shell under `native/`.
- Desktop window sizing, keyboard accelerator hooks and WebView2 navigation lifecycle.
- PWA manifest with standalone display mode.
- Static app-shell service worker that deliberately excludes provider URLs, API responses, playlist data and media streams from caching.
- Vite static bundle output.

## Remaining work

- Add Microsoft Store-compliant raster icon assets, screenshots, package identity and signing.
- Validate keyboard/controller navigation, window resizing, audio/subtitle support and supported codecs on Windows hardware.
- Complete Windows credential storage and source persistence using DPAPI/Windows Credential Manager.
- Complete privacy, Store policy, certification and physical-device QA.

The current web app foundation is not a signed Windows package and is not ready for Microsoft Store submission.
