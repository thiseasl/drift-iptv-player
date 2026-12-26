# DRIFT entitlement backend foundation

This directory contains the Supabase foundation for DRIFT device registration and website-only, permanently device-bound Premium entitlements.

## Why Supabase

Supabase provides managed PostgreSQL, Auth, row-level security and Edge Functions behind one platform-neutral API. It supports the existing native clients without coupling entitlement rules to Android, iOS or TV UI frameworks. Store verification remains server-side and can be extended with isolated Apple, Google Play and Amazon adapters.

## Included

- PostgreSQL migration for device registrations, verified entitlement grants, purchase transactions and an idempotent store-event ledger.
- RLS lets authenticated users read only their own device and entitlement metadata.
- No client writes to entitlements, purchase transactions or provider events.
- An authenticated `device-register` Edge Function that resolves the caller from Supabase Auth, upserts only that caller's installation record, returns a stable `DRFT-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX` activation code generated from 96 random bits, and issues the one-time seven-day free trial through a trusted database function.
- A website purchase ledger and short-lived QR pairing-session table, both inaccessible to client roles.
- Database guards that make purchase-to-device and entitlement-to-device bindings immutable and prevent reactivation of a revoked device.
- Entitlement snapshots scoped to the exact authenticated device, not merely the customer account.
- An authenticated `entitlement-snapshot` Edge Function that derives the current entitlement from verified grants for the exact registered device.
- Website pairing functions for QR and manual DRIFT Device ID activation, plus a short-lived activation-status check and IP-hashed rate limiting on manual code lookups.
- Stripe hosted checkout creation, signed webhook verification, idempotent event ledger processing, and hosted yearly subscription management.
- Platform registry covering Android, iOS/iPadOS, macOS, tvOS, Windows, Roku, Tizen, webOS, VIDAA, Whale, Titan, Web TV and Vega/Fire TV.
- Purchase-token storage columns are designed for encrypted values; raw tokens are never returned by API functions.

## Local setup

1. Create a Supabase project and install the Supabase CLI.
2. Link the project and apply migrations with `supabase db push`.
3. Set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` and the verified first-party `DRIFT_WEBSITE_URL` for Edge Functions. Keep `DRIFT_WEBSITE_CHECKOUT_ENABLED` unset or `false` until storefront policy, legal and end-to-end release gates are approved; set it to `true` only when authorised to enable sales.
4. Apply all migrations, including `20261218000600_drift_device_free_trial.sql` and `20261226000100_trial_168_hours.sql`.
5. Deploy `device-register`, `pairing-create` and `entitlement-snapshot`.
6. Call `device-register` with an authenticated Supabase access token; retain the returned `device.id` for API calls and display `device.deviceId` to the customer.
7. Call `pairing-create` with `{ "deviceId": "<device.id>" }` to create a ten-minute HTTPS activation URL for the QR code. The function refuses to run without a valid HTTPS `DRIFT_WEBSITE_URL`.

Do not put the service-role key in any client app, repository secret exposed to build output, or public configuration.

## Still required before production sales

The repository now includes the website activation page, Stripe-hosted checkout, signed webhook handling, pairing inspection/status, billing-portal handoff, device-scoped entitlement grants, and one-time 168-hour trial issuance. Checkout functions accept Stripe TEST-mode keys only. Production domain configuration, Supabase secrets, Stripe TEST account/price IDs, tax registrations, Billing Portal setup, legal/support details, and end-to-end test-mode validation remain outstanding. Do not enable public sales until those are completed.

## Deliberately not enabled yet

Website checkout is implemented but remains unavailable until TEST-mode secrets and the official HTTPS domain are configured. The seven-day / 168-hour free trial is issued once per device record by the trusted backend; it does not collect payment details and does not automatically convert to a paid subscription. A verified paid grant outranks an active trial. Because DRIFT does not use hardware MAC addresses, reinstall/data-reset resistance depends on each platform's persistent installation storage. Do not claim hardware-level device attestation. Production purchase buttons must remain disabled until the domain, legal pages, Stripe test-mode webhook paths and physical-device acceptance tests pass.

The displayed DRIFT Device ID is a DRIFT-generated 96-bit random identifier formatted in grouped hexadecimal characters; it is not a hardware MAC address. A real MAC is not available consistently to third-party apps across phones, computers and Smart TVs. Each registered installation receives a persistent identifier; paid entitlements are permanently bound to that device record. Reinstall, factory reset, lost identity, or a new physical device does not transfer a licence. The backend refuses activation on a different device.

## Product keys

- `drift_trial_7d`
- `drift_premium_yearly` — €9.99/year
- `drift_premium_lifetime` — €24.99 one-time

The server stores normalized entitlement state only. It never supplies IPTV playlists, provider credentials or media.
