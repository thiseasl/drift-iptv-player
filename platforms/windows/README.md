# Windows client foundation

DRIFT for Windows is a native WinUI 3 app. The UI bundle is loaded only inside
the WebView2 shell at `https://drift.local`; opening that bundle in Edge, Chrome
or any other browser does not start the player.

## Current foundation

- Shared TypeScript web TV domain and UI.
- Native WinUI 3/WebView2 project shell under `native/`.
- Desktop window sizing, F11 fullscreen, WebView keyboard focus and WebView2 navigation lifecycle.
- Windows Credential Manager vault helper for provider usernames/passwords, scoped to the signed-in Windows user.
- Credential helper validates account keys, uses generic credentials, clears temporary secret buffers and supports save/read/delete.
- Vite static bundle output, loaded only by the native Windows shell.

The WebView2 shell proxies provider HTTP and HTTPS requests through the native host so playlist, Xtream and media fetches are not blocked by browser CORS on `https://drift.local`. The shell also exposes a narrowly scoped `driftSecureStorage` host bridge for the local `https://drift.local` app origin. The shared licensing client stores the anonymous auth refresh session and generated installation ID in Windows Credential Manager. The Xtream source flow also saves provider username/password through the native vault; only the non-secret server/account-key locator is kept in browser localStorage so the vault entry can be restored on launch. Provider passwords are not persisted in browser localStorage. The bridge validates the local origin, request size, operation and account-key shape, and returns request-correlated responses.

The packaged player can keep up to eight named sources. Playlist URLs, Xtream host, username and the Credential Manager account key are stored as non-secret metadata. Selecting a saved Xtream source restores the password from Windows Credential Manager. Forgetting a source deletes that vault entry.

## Remaining work

- Add bridge lifecycle/security tests for the native credential vault.
- Add Microsoft Store-compliant raster icon assets, screenshots, package identity and signing.
- Validate keyboard/controller navigation, window resizing, audio/subtitle support and supported codecs on Windows hardware.
- Complete privacy, Store policy, certification and physical-device QA.

The current web app foundation is not a signed Windows package and is not ready for Microsoft Store submission.
