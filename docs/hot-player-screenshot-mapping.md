# DRIFT visual specification from Hot Player screenshots

**Review date:** 26 December 2026  
**Source:** 52 user-supplied Hot Player photographs of a TV app.  
**Rule:** Use layout, information hierarchy and interaction patterns only. Never copy the Hot Player name, flame logo, screenshots, or proprietary assets. DRIFT uses its own logo, navy `#080b18`, cyan `#59d5e6`, blue `#2864F0`, and a generated Device ID. Hardware MAC addresses must never be displayed or invented.

Catch Up and Time Shift appear only when a real provider capability exists (Android TV Xtream archive). Lock MAC is not implemented; Kids PIN / Device ID are the lock and identity features.

Languages remain `en`, `el`, `es`, `fr`, `de`. Extra languages shown in the reference shots are not added without translations.

## Screenshot-to-screen mapping

| # | File | Screen | Required DRIFT behaviour |
|---|---|---|---|
| 1 | IMG_5503 | Home dashboard | Logo, playlist-link status, LIVE / MOVIES / SERIES / RADIO tiles, Local badges, Reload / Settings / Language, Device ID footer |
| 2 | IMG_5504 | Live loading overlay | 4-pane live layout with progress, cancel via Back, Device ID footer |
| 3 | IMG_5505 | Live 4-pane | Sidebar, category totals, channel numbers, preview, EPG now/next, PLAYING badge |
| 4 | IMG_5506 | Movies trending | Category column with totals, TREND NOW rows grouped by provider when metadata exists |
| 5 | IMG_5507 | Series trending | Same trending layout for series |
| 6 | IMG_5508 | Radio list | Country/category column, numbered stations, preview + favourite hint |
| 7 | IMG_5509 | Replay / catch-up categories | Shown only if real catch-up data exists |
| 8 | IMG_5510 | Settings modal | Startup/search toggles, timezone, language, Kids PIN, QR for playlist upload and PIN. No Lock MAC |
| 9 | IMG_5511 | Language grid | Two-column language picker for supported languages only |
| 10 | IMG_5512 | Sidebar tooltip Dashboard | Whole-icon hit target + tooltip |
| 11 | IMG_5513 | Sidebar tooltip Favourites list | Whole-icon hit target + tooltip |
| 12 | IMG_5514 | Sidebar tooltip Full screen | Whole-icon hit target + tooltip |
| 13 | IMG_5515 | Sidebar tooltip Lock / Unlock | Kids PIN lock, not MAC lock |
| 14 | IMG_5516 | Sidebar tooltip Add to favourites | Whole-icon hit target + tooltip |
| 15 | IMG_5517 | Sidebar tooltip Search | Whole-icon hit target + tooltip |
| 16 | IMG_5518 | Sidebar tooltip Voice search | Only where the platform actually supports voice input |
| 17 | IMG_5519 | Sidebar tooltip Reload | Whole-icon hit target + tooltip |
| 18 | IMG_5520 | Sidebar tooltip Settings | Whole-icon hit target + tooltip |
| 19 | IMG_5521 | Sidebar tooltip Information | Whole-icon hit target + tooltip |
| 20 | IMG_5522 | Sidebar tooltip Exit | Confirmation before leaving |
| 21 | IMG_5523 | On-screen search keyboard | TV/remote keyboard; phones/computers may use system keyboard plus the same results pane |
| 22 | IMG_5524 | Fullscreen live player | Return rail, channel info, EPG progress, PLAYING |
| 23 | IMG_5525 | Player rail Return | Back to channel selection |
| 24 | IMG_5526 | Player rail Channels | Re-open channel list |
| 25 | IMG_5527 | Player rail Favourites | Add/remove favourite |
| 26 | IMG_5528 | Player rail Video size | Fit / Fill / Full screen |
| 27 | IMG_5529 | Player rail Replay | Restart current item when the stream allows it |
| 28 | IMG_5530 | Movie details | Poster, metadata, Continue / Play from beginning / Trailer / Favourite / Back |
| 29 | IMG_5531 | VOD player | Seek bar, remaining time, PLAYING, resolution |
| 30 | IMG_5532 | VOD rail Replay | Restart VOD |
| 31 | IMG_5533 | VOD rail Subtitles | Track picker |
| 32 | IMG_5534 | VOD rail Video size | Original / Full screen |
| 33 | IMG_5535 | VOD rail Favourites | Add/remove favourite |
| 34 | IMG_5536 | VOD rail Return | Back to details/list |
| 35 | IMG_5537 | Series seasons/episodes | Poster, seasons, episode list with watched ticks |
| 36 | IMG_5538 | Series continue dialog | Continue from timestamp or play from beginning |
| 37 | IMG_5539 | Series player Replay | Restart episode |
| 38 | IMG_5540 | Series player Video size | Aspect control |
| 39 | IMG_5541 | Series player Favourites | Favourite the series/episode |
| 40 | IMG_5542 | Series player Return | Back to episode list |
| 41 | IMG_5543 | Exit confirmation | Stay vs Exit, Device ID footer |
| 42 | IMG_5544 | Live download progress | Spinner, cancel with Back |
| 43 | IMG_5545 | Live reading 0% | Determinate progress when size is known |
| 44 | IMG_5546 | Live reading 99% | Same progress surface |
| 45 | IMG_5547 | Movies getting categories | Section-specific loading copy |
| 46 | IMG_5548 | Movies downloading | Indeterminate then determinate |
| 47 | IMG_5549 | Movies download size | Show downloaded size when known |
| 48 | IMG_5550 | Movies reading 30% | Percent progress |
| 49 | IMG_5551 | Movies organising | Final organise step |
| 50 | IMG_5552 | Series downloading | Same loading pattern for series |
| 51 | IMG_5553 | Series reading 56% | Percent progress |
| 52 | IMG_5554 | Series organising | Final organise step |

## Visual checklist

Use this after each platform UI pass. Mark `done`, `partial`, `n/a`, or `blocked`.

### Brand and identity
- [x] DRIFT logo, never Hot Player flame or name
- [x] Navy / cyan / blue palette
- [x] Device ID shown; no hardware MAC
- [x] Footer: Device ID · version · © DRIFT (macOS complete; other platforms show Device ID)

### Home
- [x] Playlist link status: licence/Device ID status; provider expiry only when supplied
- [x] LIVE, MOVIES, SERIES, RADIO tiles in one row on landscape/TV/desktop
- [x] Local badge when a cached list exists
- [x] Reload / Settings / Language
- [x] Catch Up only with real archive support (Android TV Xtream). Not added as a fake home tile elsewhere

### Live / Radio
- [x] Icon sidebar with tooltips and full-control hit targets (macOS; packaged TV titles)
- [x] Category column with totals (macOS / packaged TV)
- [x] Channel list with logos and numbers (macOS / iOS)
- [x] Preview pane with now/next EPG
- [x] Single click/tap starts mini/preview playback on phones and computers
- [x] Enlarge / fullscreen, then Back/Menu returns to channel selection

### Movies / Series
- [x] Recently-added rows from the user's own catalogue (macOS). TMDB trending is not invented
- [x] Movie details with Continue and Play from beginning (macOS)
- [x] Series seasons and episodes
- [x] Continue-from-left-off dialog (macOS)

### Player
- [x] Fullscreen live rail: Return, Channels, Favourites, Video size, Replay (macOS)
- [x] VOD rail: Return, Favourites, Video size, Subtitles, Replay (macOS)
- [ ] Subtitles and aspect controls work on the real player — implemented, physical playback not verified

### Modals
- [x] Settings with QR upload and Kids PIN, no Lock MAC
- [x] Language grid for supported languages
- [x] On-screen search keyboard on TV/desktop (macOS)
- [x] Exit confirmation
- [x] Loading/progress with cancel

### Mobile
- [x] iPhone, iPad, Android phone and tablet stay landscape-only, both directions, on every screen (manifest/plist). Device rotation not physically verified

## Platform status (26 December 2026)

| Platform | Visual match | Notes |
|---|---|---|
| macOS | partial | Running-app capture this session: home tiles/Local badges/Device ID footer, 4-pane live with Mini player / Enlarge / Back/Menu, settings timezone/QR/PIN, 2-column language grid, exit confirmation. Physical playback of real provider streams was not verified |
| iOS / iPadOS | partial | Landscape lock, home status/Local badges, mini player, language grid, player rail. Generic iOS device build and test compile succeeded. Intel simulator destinations remain unavailable |
| Android phone/tablet | partial | Landscape lock, home status/Local badges, Device ID footer, mini player, Back/Menu. Debug APK assembled; device UI not captured |
| Android TV / Fire TV Android | partial | Home LIVE/MOVIES/SERIES/RADIO tiles, Local badges, Device ID footer, live preview Back/Menu, exit confirmation. Debug APK assembled; Leanback screenshot match still incomplete |
| tvOS | partial | Home status/tiles/Local badges, Device ID footer, language grid, Mini player. tvOS 26.5 simulator build succeeded on this Intel host. Full 4-pane and player-rail match still incomplete; physical Apple TV not verified |
| Packaged TV (Tizen, webOS, VIDAA, Whale, Titan, Windows) | partial | Home status/Local badges, language grid, settings timezone/QR, preview Back/Menu, player rail. TypeScript build and host-gate tests passed. Full screenshot chrome still incomplete |
| Vega OS | partial | Home tiles/status, Local badges, language picker, exit confirmation, Device ID footer. Typecheck passed. SDK/device packaging blocked |
| Roku | partial | Home tiles/status, conditional Local labels, Power prompt, Device ID footer. Screenshot chrome incomplete; no device package this session |
| Linux | not supported | Not an approved target |

Linux is documented as unsupported unless later approved.
