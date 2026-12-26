# DRIFT website checkout and QR activation

**Decision:** DRIFT subscriptions are purchased on the official DRIFT website. The apps do not sell subscriptions, collect payment details, launch native in-app purchase flows, or invoke Apple/Google/Amazon billing. The QR code is the purchase hand-off from the app to the website.

## Customer-facing explanation

> **Unlock DRIFT Premium**
>
> DRIFT is a media player. A Premium licence unlocks the DRIFT player experience and supported Premium app features only.
>
> **It does not include TV channels, IPTV playlists, provider credentials, movies, series, or any streaming subscription.** You must add your own content source and have the rights to access it.
>
> Choose a yearly subscription or a one-time lifetime licence on our official website. Scan the QR code with your phone to view the plans and complete your purchase securely.

The app must show the exact configured website host beside the QR code and provide a selectable/copyable URL fallback. Never render a QR code for an unset, malformed, non-HTTPS, or untrusted host.

## Device identifier: Device ID remains the licence key; show a MAC on the website

A hardware MAC address is not a portable or dependable licence key for DRIFT. Modern operating systems restrict access to Wi-Fi/Ethernet MAC addresses; some expose randomized network addresses; devices can have separate Wi-Fi and Ethernet MACs; and some TV platforms do not expose a MAC address to third-party apps at all. MAC addresses can also change when network hardware or settings change and are sensitive persistent identifiers.

**Use a DRIFT-generated, installation-bound device activation ID on every platform.** When the licensing flow first initializes, generate a cryptographically random identifier, persist it in platform-appropriate app storage, and register it with the backend. Display the resulting device ID in Settings → Device / Activation and on the Premium screen, with a Copy action where supported. Also display a MAC in `xx:xx:xx:xx:xx:xx` format: the hardware MAC when the platform provides one, otherwise a stable app MAC persisted for that installation. The website or QR pairing flow binds the purchase permanently to the Device ID record. The backend, not the client, maps the ID to the internal device record. Never describe the generated Device ID as a hardware MAC address. Never generate a MAC on the website.

Requirements:
- Never derive the activation ID from a MAC address, serial number, advertising ID, IMEI or other hardware identifier.
- The displayed Device ID is the permanent licence-binding identifier. A MAC may be shown and entered for playlist association and device confirmation, but it is not the licence key.
- Website activation and upload accept and display a MAC in `xx:xx:xx:xx:xx:xx` format, including a stable app MAC when the hardware MAC is hidden. Reject obvious placeholders such as `02:00:00:00:00:00`.
- The website must not invent or generate a MAC. The customer enters the value shown by the device or app.
- The displayed device ID is the permanent licence-binding identifier. A separate QR/pairing token may be short-lived and rotated, but doing so must never change the device ID or licence binding.
- A paid licence is permanently bound to the first device record activated with it. It is non-transferable and cannot be moved, reset, replaced, or reissued for another device, including after a TV/phone/computer replacement, app uninstall, factory reset, or loss of local app data.
- Do not provide customer-facing device replacement, licence transfer, or device reset controls. Support must not silently transfer an activated licence to another device.
- A customer buying another device must purchase another licence for that device. Enforce this rule server-side, not only in the UI.
- Explain to customers: enter the DRIFT Device ID and the MAC shown by the app. The licence stays bound to the Device ID.

## What customers should see before scanning

1. Product name: DRIFT IPTV Player / DRIFT Premium.
2. A plain-language statement that the purchase is for the player software licence only.
3. A prominent statement that channels, playlists, provider credentials and content are not included.
4. Two plan choices on the website:
   - Yearly Premium: €9.99 per year, recurring; disclose renewal, cancellation and tax terms before payment.
   - Lifetime Premium: €24.99, one-time payment; no recurring subscription charge.
5. The official website domain, HTTPS security, support contact, Terms/EULA, Privacy Policy and refund/cancellation information.
6. A short activation explanation: after payment, the customer signs in or links the purchase to their DRIFT account/device; the app refreshes the verified licence.
7. A note that availability and supported features can vary by platform/version.

Prices above retain the approved commercial baseline. The website must display the actual payable localized amount and applicable taxes before checkout; do not hard-code a localized price in the app.

## QR and activation flow

1. The app registers with the DRIFT backend using a random installation ID and obtains a registered device record plus a short-lived activation code. It then requests a purchase/activation session scoped to that device record.
2. The backend returns an HTTPS website URL and a short expiry. The URL contains an opaque, single-use, non-secret pairing token; never include IPTV credentials, provider URLs, payment details, access tokens, or personal data in the QR.
3. The app renders a QR code for that exact URL, plus the DRIFT Device ID / activation code and a selectable URL fallback. On TV devices, both QR and code must be readable from normal viewing distance. The customer may enter the displayed code on the website if scanning is unavailable.
4. The customer scans the QR using a phone, opens the official website, reviews the two plans and completes checkout there.
5. The website/payment provider processes payment. The backend verifies the payment server-to-server and records an immutable purchase event. A browser redirect or client-side success message alone must never grant Premium.
6. The customer confirms the pairing session. The backend atomically and permanently binds the verified purchase to the exact registered device record that initiated the session. A purchase already bound to another device must be rejected; it must never be reassigned.
7. The app polls or refreshes the entitlement, shows confirmation, and unlocks Premium only after server verification. Expired pairing sessions can be regenerated.
8. The app supports an explicit **I already purchased — refresh licence** action for returning customers.

## Security and backend requirements

- Use HTTPS only and a configured first-party website origin. Do not invent a production domain or use a placeholder in release builds.
- Pairing tokens must be random, short-lived, single-use, rate-limited, stored hashed server-side, and bound to the initiating account/device session.
- Do not treat QR scanning, a website return URL, a local preference, a receipt screenshot, or a client callback as proof of payment.
- Verify payment provider webhooks/signatures server-side, enforce idempotency, and process refunds, disputes, cancellations, renewals and expiry.
- Store no card data in DRIFT. Use a PCI-compliant hosted checkout provider; the website owns payment collection.
- Yearly entitlements expire or renew according to verified payment-provider state. Lifetime entitlements have no expiry unless refunded/revoked under published terms.
- Keep provider credentials and IPTV source data separate from DRIFT account and purchase records.
- Cache verified entitlements only as an offline convenience; enforce a bounded offline grace policy and refresh when online.
- Do not add Apple StoreKit, Google Play Billing, Amazon IAP or other in-app purchase SDKs or purchase buttons to this flow.

## App UI requirements across platforms

- Add a **Premium / Subscription** screen reachable from Settings and from any locked Premium feature.
- Display the customer-facing explanation above, plan names and prices, QR code, website domain, permanent DRIFT Device ID, manual URL fallback, pairing expiry/countdown and entitlement refresh action.
- On phones/tablets, also provide **Open website**; on TVs, use QR + clearly labelled DRIFT Device ID / activation code and remote-friendly focus. Do not label this value as a MAC address.
- Provide states for loading QR, ready to scan, waiting for payment, activation confirmed, expired pairing code, no network, payment not yet verified, and support needed.
- Never ask users to enter card details in the app.
- If the website URL or backend pairing service is not configured, show a clear unavailable message; never display a fake QR.

## Required website pages and checkout content

- Pricing page with yearly and lifetime comparison.
- Checkout and payment confirmation pages.
- Account sign-in/linking and device activation.
- Purchase history and yearly cancellation/renewal management.
- Terms/EULA, Privacy Policy, Refund Policy, contact/support and a clear no-channels/no-content disclaimer.

## Release gates

- Confirm and configure the production website domain and backend environment.
- Implement account identity, registered device ID, activation-code and pairing-session create/status/redeem endpoints.
- Implement hosted checkout, payment webhook verification and entitlement reconciliation.
- Implement platform UI and QR generation/scan activation tests.
- Test success, pending payment, failed payment, duplicate webhook, refund, yearly renewal/cancellation, lifetime purchase, expired QR, replayed token, offline refresh, and attempts to reuse one purchase on a second device or transfer it after reinstall/reset. Confirm those transfer attempts are rejected.
- Keep production purchase/activation entry points disabled until the website, backend verification, legal pages and end-to-end tests are deployed.


## Implementation status — 18 December 2026

The current implementation branch includes:

- Supabase schema and migrations for permanent DRIFT Device IDs, one-time seven-day / 168-hour trial grants, per-device website purchases, pairing sessions, terminal refund/dispute state, Stripe event ordering, full platform registry and rate-limited manual activation-code lookups.
- Authenticated device registration and device-scoped entitlement snapshots.
- Ten-minute QR pairing sessions, manual Device ID activation, pairing inspection/status, Stripe-hosted checkout, signed webhook verification, refund/dispute reconciliation and hosted yearly subscription management.
- Server-side Stripe price validation for EUR 9.99/year recurring and EUR 24.99 one-time lifetime, plus automatic tax and tax-ID collection. Checkout, webhooks and billing-portal calls reject live-mode Stripe keys and objects.
- Static website activation, checkout hand-off, customer policy draft pages and deployment instructions.
- Client activation surfaces and local QR generation for Android, iOS/iPadOS, macOS, tvOS, Windows WebView2, Roku, Vega and the shared browser-TV family (Tizen, webOS, VIDAA, Whale and Titan).

### Platform storage notes

- Android: app-generated installation UUID in app-private storage; anonymous auth session encrypted with Android Keystore-backed AES-GCM.
- iOS/iPadOS, macOS and tvOS: installation identity and anonymous auth session in Keychain; QR generated locally with Core Image.
- Windows: WebView2 uses a narrow native bridge to Windows Credential Manager.
- Roku: random installation UUID from the Roku device-info API; auth session encrypted with the device-scoped Roku crypto API; QR generated locally with the vendored MIT component.
- Browser TV: local QR generation; browser auth session uses origin-scoped localStorage.
- Vega: local QR generation and activation UI are present. PR #234 adds bounded licensing requests and preserves the existing anonymous device identity if session refresh fails. The anonymous refresh token still uses unencrypted app-private AsyncStorage. This is a production release blocker until a supported secure-storage mechanism is available and validated on physical Vega devices.

### Still required before public sales

Production Supabase project configuration, anonymous sign-in enablement, official HTTPS website domain, Stripe TEST account and price IDs, Stripe Tax registrations, Billing Portal configuration, verified webhook endpoint, reviewed legal pages and support contact, and end-to-end testing on physical devices remain outstanding. The seven-day / 168-hour trial is issued on first successful device registration and does not auto-renew. The legal pages currently contain explicit draft placeholders. Do not enable payments until those gates are completed.

### App-store distribution policy gate

The website-only checkout model is a product requirement, not proof that every app store permits external purchase links for digital software features. Before submitting iOS/iPadOS, tvOS, Google Play/Android TV, Amazon Appstore/Fire TV or other store builds, review the then-current storefront rules for external purchase steering, alternative billing, QR codes and feature unlocks. Keep website checkout disabled in any storefront build that does not permit the proposed flow; do not silently add native billing.
