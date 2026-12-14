# DRIFT IPTV PLAYER — product roadmap

## Product

DRIFT is an IPTV player. It does not provide channels or streaming subscriptions.
Users connect their own M3U/M3U8 playlist or Xtream Codes account and are
responsible for having the rights to access that content.

## Brand

- Product name: **DRIFT IPTV PLAYER**.
- Use the supplied DRIFT artwork for the app icon and TV banners.
- Keep the dark interface with cyan, electric blue and violet accents matching
  the supplied icon.
- Maintain a consistent product identity and feature expectations across
  supported platforms, adapting navigation and interaction to each device.

## Target platforms and stores

| Platform | Store | Implementation direction |
|---|---|---|
| iPhone and iPad | Apple App Store | Native iOS playback and touch-first UI; share domain logic where practical |
| Android phones and tablets | Google Play | Android app with responsive touch UI |
| Android TV | Google Play | Current Kotlin, Compose for TV and Media3 app |
| Amazon Fire TV (Android-based) | Amazon Appstore | Reuse the Android player where compatible, then validate remote and playback behavior |
| Amazon Fire TV (Vega OS) | Amazon Appstore | Separate Vega OS client; Android APK is not compatible |
| Samsung Smart TV | Samsung TV Apps | Tizen app and platform playback integration |
| LG Smart TV | LG Content Store | webOS app and platform playback integration |
| Windows | Microsoft Store | Native or supported Windows client and packaged distribution |
| Roku | Roku Channel Store | BrightScript/SceneGraph client and Roku playback integration |
| VIDAA | VIDAA app ecosystem | Platform-specific client; partner access and certification required |
| Whale TV | Whale TV app ecosystem | Platform-specific client; partner access and certification required |
| Titan OS | Titan OS app ecosystem | Platform-specific client; partner access and certification required |

The repository now contains development foundations for Android TV and mobile, iOS/iPadOS, Android-based Fire TV, Fire TV Vega OS, and browser-runtime TV clients staged for Samsung Tizen and LG webOS. These foundations are not equivalent to store-ready support. Windows distribution and Roku/VIDAA/Whale TV/Titan OS still require further platform-specific implementation. The platform readiness document tracks the actual implementation and certification work for each target.

## Player features

- M3U/M3U8 playlist URL and Xtream Codes setup.
- Live TV, movies, series and electronic programme guide (EPG).
- Search, categories, favourites, watch history and playback controls.
- Keep playlists and provider credentials on the device by default, using each
  platform's secure storage facilities.
- The player supplies no media content.

The Android TV codebase implements the broadest player feature set today. Other clients are at earlier stages and must reach feature parity through platform-specific work rather than assuming that shared parsing or a successful CI build means full support.
Cross-platform work should reuse domain behavior, shared specifications and
test fixtures where practical, while keeping playback, storage, lifecycle and
remote/touch interfaces native to each platform.

## Pricing and commercial model

The agreed launch pricing strategy is:

| Offer | Price | Terms |
|---|---:|---|
| Free trial | **€0 for 7 days** | Full-feature trial, subject to each store's trial and billing rules |
| Yearly Premium | **€9.99/year** | Recurring annual subscription |
| Lifetime Premium | **€24.99 once** | One-time purchase for lifetime access to the DRIFT app |
| Launch lifetime promotion | **€19.99 once** | Promotional price, €5 / 20% below the standard lifetime price; available for a defined launch period |

Commercial rules and implementation notes:

- Lifetime means a perpetual entitlement to use the DRIFT software, subject to
  the applicable terms; it does not include IPTV playlists, channels,
  subscriptions or media content.
- Eligible product updates are included while DRIFT continues to support the
  relevant platform. Do not promise third-party services or platform support
  forever.
- The intended product experience is one DRIFT ecosystem. Whether a purchase
  made in one store unlocks apps distributed by other stores must be designed
  around each storefront's rules, receipt verification, account linking and
  technical constraints. Do not advertise universal cross-store unlocking
  until it is implemented and validated.
- Trial eligibility, trial start, renewal, cancellation, refunds, taxes,
  regional price tiers and promotional eligibility must be defined per store.
- Store billing and entitlement handling are not yet implemented in this app.
  Do not enable purchases until billing, server-side verification, restore
  purchases, account/device rules, customer support and legal disclosures have
  been implemented and tested.
- The €19.99 launch promotion must have a defined start/end condition and must
  not silently replace the €24.99 standard lifetime price.

## Release strategy

The product goal is a **coordinated multi-platform launch**, not a public
Android-first release followed by unrelated later launches.

All target platforms must be included in architecture, product requirements,
planning, development and QA from the beginning. Work can proceed in parallel
where dependencies allow. Shared product behavior should be specified once,
with platform-specific implementations and release gates.

A coordinated launch does not mean bypassing individual store approval
processes. Store submissions, partner reviews, certification, device testing
and approval dates are outside the team's full control. Plan submissions so
that all launch targets are approved and release-ready for the same launch
window; if a platform's approval is delayed, make an explicit launch decision
rather than claiming it is available.

## Development priorities

1. Audit and stabilize the existing Android TV application without treating
   it as the only product target.
2. Approve the complete cross-platform architecture and shared product
   specification before major migrations.
3. Define shared domain contracts and test fixtures for M3U, Xtream, EPG,
   catalogue semantics, playback state, profiles, favourites and entitlements.
4. Build coordinated platform clients, using native playback, UI, secure
   storage, lifecycle and input integrations where required.
5. Build the account, licensing and entitlement services needed for the
   agreed commercial model; keep cross-store purchase recognition subject to
   store policy and verified implementation.
6. Run platform-specific device QA, security review, accessibility checks and
   performance testing.
7. Prepare store listings, signed packages, privacy disclosures, support
   processes and certification submissions for every target.
8. Coordinate approvals and make all launch-ready platforms available in one
   planned launch window.

## TODO — website, payments and launch operations

- [ ] Publish the DRIFT web portal on a permanent HTTPS domain and replace the
  local-network QR destination where appropriate. The current QR link is
  unique to an app session and works only while the TV/app and phone share a
  local network.
- [ ] Select and integrate the required payment and entitlement services.
  Keep payments disabled until merchant verification, receipt validation,
  bank settlement, refunds and customer support flows are implemented and
  verified.
- [ ] Define account creation, device limits, account recovery and the exact
  cross-platform purchase/unlock rules before implementing licensing.
- [ ] Define trial eligibility, cancellation, renewal and refund behavior for
  every storefront.
- [ ] Configure the €24.99 standard lifetime price and the time-limited
  €19.99 launch promotion in each applicable storefront.
- [ ] Finalize terms, privacy policy, EULA, content responsibility notice and
  store-specific disclosures before enabling purchases.
- [ ] Track developer/partner account access, signing credentials, device
  coverage, certification requirements and store approval status for every
  platform.
