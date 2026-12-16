# DRIFT entitlement backend foundation

This directory contains the first deployable Supabase foundation for DRIFT account-linked entitlements and device registration.

## Why Supabase

Supabase provides managed PostgreSQL, Auth, row-level security and Edge Functions behind one platform-neutral API. It supports the existing native clients without coupling entitlement rules to Android, iOS or TV UI frameworks. Store verification remains server-side and can be extended with isolated Apple, Google Play and Amazon adapters.

## Included

- PostgreSQL migration for device registrations, verified entitlement grants, purchase transactions and an idempotent store-event ledger.
- RLS lets authenticated users read only their own device and entitlement metadata.
- No client writes to entitlements, purchase transactions or provider events.
- An authenticated `device-register` Edge Function that resolves the caller from Supabase Auth and upserts only that caller's installation record.
- An authenticated `entitlement-snapshot` Edge Function that derives the current entitlement from verified grants.
- Purchase-token storage columns are designed for encrypted values; raw tokens are never returned by API functions.

## Local setup

1. Create a Supabase project and install the Supabase CLI.
2. Link the project and apply migrations with `supabase db push`.
3. Set `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` for Edge Functions.
4. Deploy `device-register` and `entitlement-snapshot`.
5. Call each function with an authenticated Supabase access token.

Do not put the service-role key in any client app, repository secret exposed to build output, or public configuration.

## Deliberately not enabled yet

This foundation does not grant trials, accept purchase claims, or mark purchases verified. Those operations must be implemented only after adding and testing the relevant store server APIs and webhook authentication:

- Apple App Store Server API and App Store Server Notifications V2.
- Google Play Developer API and Real-time Developer Notifications.
- Amazon Appstore receipt validation and subscription notifications.

The 7-day trial must be granted by a trusted server policy and cannot be reset by reinstalling an app or creating another local profile. Storefront-specific trial eligibility and payment conversion disclosures must be preserved. Production purchase buttons must remain disabled until all verification, restore, renewal, refund, revocation and sandbox acceptance tests pass.

The installation ID is an app-generated identifier, not hardware attestation. Device limits and enforcement are intentionally not imposed until the product owner selects a policy and platform-specific identity behavior is validated.

## Product keys

- `drift_trial_7d`
- `drift_premium_yearly` — €9.99/year
- `drift_premium_lifetime` — €24.99 one-time

The server stores normalized entitlement state only. It never supplies IPTV playlists, provider credentials or media.
