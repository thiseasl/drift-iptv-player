# Windows client foundation

DRIFT for Windows is a native WinUI 3 shell hosting the shared browser-runtime TV
application through Microsoft Edge WebView2. The shell is intended for Microsoft
Store/MSIX distribution and provides a proper desktop window, keyboard behavior
and offline-safe application startup.

## Current foundation

- Shared TypeScript web TV domain and UI.
- Native WinUI 3/WebView2 project shell under `native/`.
- Desktop window sizing, keyboard accelerator hooks and WebView2 navigation lifecycle.
- Windows Credential Manager vault helper for provider usernames/passwords, scoped to the signed-in Windows user.
- Credential helper validates account keys, uses generic credentials, clears temporary secret buffers and supports save/read/delete.
- PWA manifest with standalone display mode.
- Static app-shell service worker that deliberately excludes provider URLs, API responses, playlist data and media streams from caching.
- Vite static bundle output.

The WebView source setup now calls the native vault through a narrow bridge that accepts only save/read/delete operations from the trusted `https://drift.local` origin. Provider passwords are stored in Windows Credential Manager; the browser persists only the non-secret host, username and opaque account key needed to restore the connection form. If the native vault is unavailable, the source form remains usable for the current session but does not silently persist the password.

## Remaining work

- Wire the native credential vault to the source-management UI through a narrowly scoped, origin-validated WebView2 bridge.
- Persist non-secret source metadata and profile settings without storing provider passwords in browser storage.
- Add Microsoft Store-compliant raster icon assets, screenshots, package identity and signing.
- Validate keyboard/controller navigation, window resizing, audio/subtitle support and supported codecs on Windows hardware.
- Complete privacy, Store policy, certification and physical-device QA.

The current web app foundation is not a signed Windows package and is not ready for Microsoft Store submission.
