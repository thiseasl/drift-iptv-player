# DRIFT entitlement backend foundation

This directory contains the Supabase foundation for DRIFT device registration and website-only, permanently device-bound Premium entitlements.

## Why Supabase

Supabase provides managed PostgreSQL, Auth, row-level security and Edge Functions behind one platform-neutral API. It supports the existing native clients without coupling entitlement rules to Android, iOS or TV UI frameworks. Store verification remains server-side and can be extended with isolated Apple, Google Play and Amazon adapters.

## Included

- PostgreSQL migration for device registrations, verified entitlement grants, purchase transactions and an idempotent store-event ledger.
- RLS lets authenticated users read only their own device and entitlement metadata.
- No client writes to entitlements, purchase transactions or provider events.
- An authenticated `device-register` Edge Function that resolves the caller from Supabase Auth, upserts only that caller's installation record, and returns a stable `DRFT-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX` activation code generated from 96 random bits.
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
3. Set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` and the verified first-party `DRIFT_WEBSITE_URL` for Edge Functions.
4. Apply all migrations, including `20261218000100_website_device_licensing.sql`.
5. Deploy `device-register`, `pairing-create` and `entitlement-snapshot`.
6. Call `device-register` with an authenticated Supabase access token; retain the returned `device.id` for API calls and display `device.deviceId` to the customer.
7. Call `pairing-create` with `{ "deviceId": "<device.id>" }` to create a ten-minute HTTPS activation URL for the QR code. The function refuses to run without a valid HTTPS `DRIFT_WEBSITE_URL`.

Do not put the service-role key in any client app, repository secret exposed to build output, or public configuration.

## Still required before production sales

The migration and `pairing-create` function establish permanent device binding and short-lived QR session creation. The live payment-provider checkout, signed payment webhook, website activation page, pairing redemption/status endpoints, and purchase-to-entitlement grant transaction are not yet implemented. Do not mark purchases paid from client callbacks. Implement and test those server-side integrations before enabling sales.

## Deliberately not enabled yet

This foundation does not grant trials, accept purchase claims, or mark purchases verified. Those operations must be implemented only after adding and testing the relevant store server APIs and webhook authentication:

- Apple App Store Server API and App Store Server Notifications V2.
- Google Play Developer API and Real-time Developer Notifications.
- Amazon Appstore receipt validation and subscription notifications.

The 7-day trial must be granted by a trusted server policy and cannot be reset by reinstalling an app or creating another local profile. Storefront-specific trial eligibility and payment conversion disclosures must be preserved. Production purchase buttons must remain disabled until all verification, restore, renewal, refund, revocation and sandbox acceptance tests pass.

The displayed DRIFT Device ID is a generated MAC-style identifier, not a literal hardware MAC address. A real MAC is not available consistently to third-party apps across phones, computers and Smart TVs. Each registered installation receives a persistent identifier; paid entitlements are permanently bound to that device record. Reinstall, factory reset, lost identity, or a new physical device does not transfer a licence. The backend refuses activation on a different device.

## Product keys

- `drift_trial_7d`
- `drift_premium_yearly` — €9.99/year
- `drift_premium_lifetime` — €24.99 one-time

The server stores normalized entitlement state only. It never supplies IPTV playlists, provider credentials or media.
