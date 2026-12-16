# DRIFT entitlement backend foundation

This directory contains the first deployable Supabase foundation for DRIFT account-linked entitlements.

## Why Supabase

Supabase provides managed PostgreSQL, Auth, row-level security and Edge Functions behind one platform-neutral API. It supports the existing native clients without coupling entitlement rules to Android, iOS or TV UI frameworks. Store verification remains server-side and can be extended with isolated Apple, Google Play and Amazon adapters.

## Included

- PostgreSQL migration for devices, entitlement grants, purchase transactions and an idempotent provider-event ledger.
- RLS that lets authenticated users read only their own device and entitlement metadata.
- No client writes to entitlements, purchase transactions or provider events.
- An authenticated `entitlement-snapshot` Edge Function. It resolves the user from the Supabase Auth bearer token and derives the current entitlement from verified grants.
- Purchase-token storage columns are designed for encrypted values; raw tokens are never returned by the snapshot endpoint.

## Local setup

1. Create a Supabase project and install the Supabase CLI.
2. Link the project and apply migrations with `supabase db push`.
3. Set `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` for Edge Functions.
4. Deploy `entitlement-snapshot`.
5. Call it with an authenticated Supabase access token and an empty JSON object.

Do not put the service-role key in any client app, repository secret exposed to build output, or public configuration.

## Deliberately not enabled yet

This foundation does not grant trials, accept purchase claims, or mark purchases verified. Those operations must be implemented only after adding and testing the relevant store server APIs and webhook authentication:

- Apple App Store Server API and App Store Server Notifications V2.
- Google Play Developer API and Real-time Developer Notifications.
- Amazon Appstore receipt validation and subscription notifications.

The 7-day trial must be granted by a trusted server policy and cannot be reset by reinstalling an app or creating another local profile. Storefront-specific trial eligibility and payment conversion disclosures must be preserved. Production purchase buttons must remain disabled until all verification, restore, renewal, refund, revocation and sandbox acceptance tests pass.

## Product keys

- `drift_trial_7d`
- `drift_premium_yearly` — €9.99/year
- `drift_premium_lifetime` — €24.99 one-time

The server stores normalized entitlement state only. It never supplies IPTV playlists, provider credentials or media.
