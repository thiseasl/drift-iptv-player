# DRIFT pricing, website checkout and entitlements

**Commercial decision:** Customers purchase DRIFT Premium on the official DRIFT website. There are no in-app purchases, native store billing flows, or payment collection inside any DRIFT client.

## 1. Product and approved prices

DRIFT is a media-player application only. A Premium licence unlocks the DRIFT software and supported Premium app features. It does **not** provide IPTV playlists, channels, provider credentials, films, series, streams, or any media subscription. Customers supply their own sources and are responsible for having the rights to access them.

| Offer | Approved price | Payment | Entitlement |
|---|---:|---|---|
| Free trial | €0.00 for 7 days / 168 hours | No charge; issued once by the backend on first device registration | Full Premium access until the recorded trial expiry |
| Yearly Premium | €9.99/year | Recurring annual payment on the DRIFT website | Active while the verified yearly plan is paid and entitled |
| Lifetime Premium | €24.99 | One-time payment on the DRIFT website | Non-expiring DRIFT Premium entitlement |

The prices are the approved EUR baseline. The website must display the actual localized payable amount, taxes and renewal terms before payment. Do not invent promotional pricing. The previously approved seven-day free trial remains part of the offer. It is not a paid checkout and does not automatically convert into a subscription; after the trial expires, the customer can choose yearly or lifetime on the official website.

## 2. Checkout channel

- The app presents a Premium screen with the player-only disclaimer, plan summary, QR code and official website domain.
- The QR opens an HTTPS page on the configured DRIFT website.
- The customer chooses yearly or lifetime and completes payment on that website using its hosted checkout provider.
- The app never asks for card/payment details and does not invoke StoreKit, Google Play Billing, Amazon IAP or any native in-app purchase API.
- Phone/tablet clients may offer an **Open website** action in addition to the QR. TV clients must support QR and a manual pairing code/URL fallback.
- The app offers **I already purchased — refresh licence** to re-check a verified entitlement.

See [website checkout and QR activation](web-checkout-and-qr-activation.md) for the full UX, backend contract, security requirements and release gates.

## 3. Entitlement model

The backend is authoritative. A client-side boolean, local clock, editable preference, QR scan, browser redirect, payment screenshot or client callback cannot grant Premium.

Supported entitlement types:
- `FREE_TRIAL`: full Premium access for seven days / 168 hours from first successful device registration, issued once per registered device by the backend. It does not collect payment details or automatically renew. A verified paid yearly or lifetime grant outranks an active trial.
- `PREMIUM_YEARLY`: active only while the payment provider confirms the annual subscription is entitled; handle renewal, cancellation at period end, payment failure, grace period, refund and revocation.
- `PREMIUM_LIFETIME`: non-expiring one-time DRIFT Premium entitlement, subject to verified refund/revocation state.
- `FREE`: no active trial or paid entitlement.

Keep DRIFT purchase state separate from IPTV provider credentials and playlist data. Each paid entitlement is permanently bound to the first device record activated with it and is non-transferable. The free trial is separately limited to one grant per device record; reinstall/data-reset resistance depends on the platform's persistent installation storage and is not hardware-MAC attested. A new TV, phone, computer, reinstall, factory reset, or lost device identity does not qualify for licence migration; the customer must purchase a new licence for a new device. Enforce this on the backend. The normalized entitlement should include type, active state, start time, nullable expiry, payment source, verification state and last verification time.

## 4. Website and backend responsibilities

1. Configure and verify the official HTTPS website domain.
2. Provide pricing, hosted checkout, account sign-in/linking, purchase history, yearly cancellation/renewal management, Terms/EULA, Privacy Policy, Refund Policy and support.
3. Issue one backend-controlled seven-day free trial on first registration; prevent duplicate trial grants for the same device record.
4. Create short-lived, single-use QR pairing sessions. QR payloads may contain only an opaque pairing token and the official HTTPS URL; never IPTV credentials, payment data, personal data or reusable access tokens.
5. Verify payment provider webhooks server-to-server with signature validation and idempotency.
6. Bind verified purchases to the customer's DRIFT account and issue normalized entitlements.
7. Reconcile renewal, cancellation, expiry, refund, dispute and revocation events.
8. Provide authenticated device registration and entitlement snapshot APIs. Permanently bind each purchase to one device record; reject attempts to reuse or transfer it to another device. Do not expose customer-facing device replacement or licence-transfer operations.

Do not store payment card details in DRIFT or its backend. Use a compliant hosted checkout provider. Do not trust browser return URLs or client-supplied payment status.

## 5. Existing backend baseline and production gates

Supabase remains the implementation baseline for accounts/devices/entitlement snapshots. Device registration, one-time seven-day trial issuance, device-scoped entitlement snapshots, QR/manual pairing, Stripe checkout and signed webhook integration are implemented in the branch; production project configuration, secrets and end-to-end deployment remain outstanding.

Do not enable production activation until:
- The production website domain and Supabase environment are configured.
- Account identity, QR pairing create/status/redeem endpoints are implemented.
- Hosted checkout and signed payment webhooks are implemented and tested.
- Verified purchases are mapped to entitlements server-side.
- Yearly renewal/cancellation and lifetime purchase/refund paths are covered.
- Clients across platforms display the same player-only explanation and refresh verified entitlements.
- Legal, privacy, refund, support and tax disclosures are published.
- End-to-end tests cover successful, pending, failed, duplicate, refunded, expired, replayed and offline cases.

## 6. Internal offer keys

- `drift_trial_7d`
- `drift_premium_yearly`
- `drift_premium_lifetime`

These are internal keys, not payment-provider product IDs. Provider identifiers and webhook secrets must be configured server-side and must never be embedded in client applications.
