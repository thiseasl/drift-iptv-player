# DRIFT IPTV PLAYER — product roadmap

## Product

DRIFT is an IPTV player. It does not provide channels or streaming subscriptions.
Users connect their own M3U/M3U8 playlist or Xtream Codes account and are
responsible for having the rights to access that content.

## Brand

- Product name: **DRIFT IPTV PLAYER**.
- Use the supplied DRIFT artwork for the app icon and Android TV banner.
- Keep the dark interface with cyan, electric blue and violet accents matching
  the supplied icon.

## Target platforms and stores

| Platform | Store | Implementation direction |
|---|---|---|
| iPhone and iPad | Apple App Store | Native iOS playback and touch-first UI; share domain logic where practical |
| Android phones and tablets | Google Play | Android app with responsive touch UI |
| Android TV | Google Play | Current Kotlin, Compose for TV and Media3 app |
| Amazon Fire TV | Amazon Appstore | Reuse the Android player where compatible, then validate remote and playback behavior |
| Samsung Smart TV | Samsung TV Apps | Tizen app and platform playback integration |
| LG Smart TV | LG Content Store | webOS app and platform playback integration |

The current repository implements the Android TV edition. The other targets
require platform work and are not represented as supported builds yet.

## Player features

- M3U/M3U8 playlist URL and Xtream Codes setup.
- Live TV, movies, series and electronic programme guide (EPG).
- Search, categories, favourites, watch history and playback controls.
- Keep playlists and provider credentials on the device by default.
- The player supplies no media content.

The Android TV codebase already implements much of the player feature set.
Cross-platform work should reuse domain behavior where practical and keep
playback and remote/touch interfaces native to each platform.

## Proposed pricing

- Seven-day full-access trial.
- Premium yearly plan: **€9.99/year**.
- Premium lifetime plan: **€14.99 once**.

These are product targets from the planning conversation. Store billing,
entitlement handling, and trial activation are not implemented in this app.
The start of the trial and whether a purchase unlocks multiple devices still
need a product decision before account and licensing work begins.

## Development sequence

1. Rebrand and stabilize the existing Android TV application.
2. Refine first-run setup, playlist management, navigation and playback UX.
3. Add Android phone/tablet layouts and validate Android TV and Fire TV behavior.
4. Extract shared models, playlist parsing and account-independent domain logic.
5. Build iPhone/iPad with native iOS playback and a touch-first interface.
6. Build Samsung Tizen and LG webOS clients with TV remote navigation and
   platform playback.
7. Add store-compliant billing and entitlement services after the trial and
   cross-device rules are decided.
8. Prepare each store's listing, device testing, privacy disclosures and
   submission materials.

## TODO — website and payments

- [ ] Publish the DRIFT web portal on a permanent HTTPS domain and replace
  the local-network QR destination where appropriate. The current QR link is
  unique to an app session and works only while the TV/app and phone share a
  local network.
- [ ] Choose and integrate a payment provider for device activation, then
  configure merchant verification, bank account settlement and payouts to the
  owner's bank account. Keep payments disabled until this is implemented and
  verified; the current portal does not collect money.
- [ ] Finalize activation prices, trial rules, and terms/privacy pages before
  enabling purchases.
