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

The WebView2 shell exposes a narrowly scoped `driftSecureStorage` host bridge for the local `https://drift.local` app origin. The shared licensing client stores the anonymous auth refresh session and generated installation ID in Windows Credential Manager. The Xtream source flow also saves provider username/password through the native vault; only the non-secret server/account-key locator is kept in browser localStorage so the vault entry can be restored on launch. Provider passwords are not persisted in browser localStorage. The bridge validates the local origin, request size, operation and account-key shape, and returns request-correlated responses.

## Remaining work

- Wire the native credential vault to the source-management UI and add bridge lifecycle/security tests.
- Persist non-secret source metadata and profile settings without storing provider passwords in browser storage.
- Add Microsoft Store-compliant raster icon assets, screenshots, package identity and signing.
- Validate keyboard/controller navigation, window resizing, audio/subtitle support and supported codecs on Windows hardware.
- Complete privacy, Store policy, certification and physical-device QA.

The current web app foundation is not a signed Windows package and is not ready for Microsoft Store submission.
