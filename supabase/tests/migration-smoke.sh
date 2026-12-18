#!/usr/bin/env bash
set -euo pipefail

psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE service_role NOLOGIN BYPASSRLS;
CREATE SCHEMA auth;
CREATE TABLE auth.users (id uuid PRIMARY KEY);
CREATE FUNCTION auth.uid()
RETURNS uuid
LANGUAGE sql
STABLE
AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
GRANT USAGE ON SCHEMA auth TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION auth.uid() TO anon, authenticated, service_role;
SQL

psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261216000100_drift_entitlements.sql
# Reapplying the original schema must be safe.
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261216000100_drift_entitlements.sql
# Apply permanent website licence/device identity rules.
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000100_website_device_licensing.sql

psql -v ON_ERROR_STOP=1 <<'SQL'
INSERT INTO auth.users (id) VALUES
  ('11111111-1111-4111-8111-111111111111'),
  ('22222222-2222-4222-8222-222222222222');

INSERT INTO public.drift_devices (user_id, installation_id, platform)
VALUES
  ('11111111-1111-4111-8111-111111111111', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'ios'),
  ('22222222-2222-4222-8222-222222222222', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'android');

INSERT INTO public.drift_entitlement_grants (
  user_id, device_id, entitlement_type, status, source_store, product_key,
  starts_at, expires_at, verified_at, external_transaction_id
) VALUES
  (
    '11111111-1111-4111-8111-111111111111',
    (SELECT id FROM public.drift_devices WHERE user_id = '11111111-1111-4111-8111-111111111111'),
    'PREMIUM_YEARLY', 'active', 'apple', 'drift_premium_yearly',
    now(), now() + interval '1 year', now(), 'ios-test-transaction'
  ),
  (
    '22222222-2222-4222-8222-222222222222',
    (SELECT id FROM public.drift_devices WHERE user_id = '22222222-2222-4222-8222-222222222222'),
    'PREMIUM_LIFETIME', 'active', 'google_play', 'drift_premium_lifetime',
    now(), null, now(), 'android-test-transaction'
  );
SQL

# Device IDs are generated once; paid grants cannot be rebound and revoked
# registrations cannot be reactivated.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $
DECLARE
  first_device uuid;
  second_device uuid;
  first_code text;
BEGIN
  SELECT id, activation_code INTO first_device, first_code
  FROM public.drift_devices
  WHERE user_id = '11111111-1111-4111-8111-111111111111';
  SELECT id INTO second_device
  FROM public.drift_devices
  WHERE user_id = '22222222-2222-4222-8222-222222222222';

  IF first_code IS NULL OR first_code !~ '^DRFT-[A-F0-9]{12}
psql -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
DO $$
BEGIN
  IF (SELECT count(*) FROM public.drift_devices) <> 1 THEN
    RAISE EXCEPTION 'RLS did not isolate device rows by user';
  END IF;
  IF (SELECT count(*) FROM public.drift_entitlement_grants) <> 1 THEN
    RAISE EXCEPTION 'RLS did not isolate entitlement rows by user';
  END IF;
END
$$;
ROLLBACK;
SQL

# Client roles must not read purchase tokens or provider-event records.
if psql -v ON_ERROR_STOP=1 -c "SET ROLE authenticated; SELECT * FROM public.drift_purchase_transactions;" >/dev/null 2>&1; then
  echo "Authenticated role unexpectedly read purchase transaction data."
  exit 1
fi
if psql -v ON_ERROR_STOP=1 -c "SET ROLE authenticated; SELECT * FROM public.drift_entitlement_events;" >/dev/null 2>&1; then
  echo "Authenticated role unexpectedly read provider event data."
  exit 1
fi

# The service role can access both users' rows for trusted server processing.
psql -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SET LOCAL ROLE service_role;
DO $$
BEGIN
  IF (SELECT count(*) FROM public.drift_devices) <> 2 THEN
    RAISE EXCEPTION 'Service role should bypass device RLS';
  END IF;
END
$$;
ROLLBACK;
SQL
 THEN
    RAISE EXCEPTION 'Missing DRIFT activation code';
  END IF;

  BEGIN
    UPDATE public.drift_entitlement_grants
    SET device_id = second_device
    WHERE user_id = '11111111-1111-4111-8111-111111111111';
    RAISE EXCEPTION 'Entitlement device rebinding unexpectedly succeeded';
  EXCEPTION WHEN check_violation THEN
    NULL;
  END;

  BEGIN
    UPDATE public.drift_devices SET revoked_at = now() WHERE id = first_device;
    UPDATE public.drift_devices SET revoked_at = null WHERE id = first_device;
    RAISE EXCEPTION 'Device reactivation unexpectedly succeeded';
  EXCEPTION WHEN check_violation THEN
    NULL;
  END;
END
$;
SQL

# An authenticated user can read only their own devices and entitlement grants.
psql -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
DO $$
BEGIN
  IF (SELECT count(*) FROM public.drift_devices) <> 1 THEN
    RAISE EXCEPTION 'RLS did not isolate device rows by user';
  END IF;
  IF (SELECT count(*) FROM public.drift_entitlement_grants) <> 1 THEN
    RAISE EXCEPTION 'RLS did not isolate entitlement rows by user';
  END IF;
END
$$;
ROLLBACK;
SQL

# Client roles must not read purchase tokens or provider-event records.
if psql -v ON_ERROR_STOP=1 -c "SET ROLE authenticated; SELECT * FROM public.drift_purchase_transactions;" >/dev/null 2>&1; then
  echo "Authenticated role unexpectedly read purchase transaction data."
  exit 1
fi
if psql -v ON_ERROR_STOP=1 -c "SET ROLE authenticated; SELECT * FROM public.drift_entitlement_events;" >/dev/null 2>&1; then
  echo "Authenticated role unexpectedly read provider event data."
  exit 1
fi

# The service role can access both users' rows for trusted server processing.
psql -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SET LOCAL ROLE service_role;
DO $$
BEGIN
  IF (SELECT count(*) FROM public.drift_devices) <> 2 THEN
    RAISE EXCEPTION 'Service role should bypass device RLS';
  END IF;
END
$$;
ROLLBACK;
SQL
