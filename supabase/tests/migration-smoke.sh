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
# The baseline migration remains idempotent.
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261216000100_drift_entitlements.sql
# Apply website checkout and permanent device binding.
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000100_website_device_licensing.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000200_stripe_website_checkout.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000300_website_event_ledger.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000400_drift_platform_registry.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000500_pairing_rate_limits.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261218000600_drift_device_free_trial.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261219000100_preserve_paid_access_until_period_end.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261226000100_trial_168_hours.sql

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

# Assert activation IDs are present, unique, and in the customer-facing format.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $$
DECLARE
  first_device uuid;
  second_device uuid;
  first_code text;
  second_code text;
  rejected boolean := false;
BEGIN
  SELECT id, activation_code INTO first_device, first_code
  FROM public.drift_devices
  WHERE user_id = '11111111-1111-4111-8111-111111111111';
  SELECT id, activation_code INTO second_device, second_code
  FROM public.drift_devices
  WHERE user_id = '22222222-2222-4222-8222-222222222222';

  IF first_code IS NULL OR first_code !~ '^DRFT-[A-F0-9]{4}(-[A-F0-9]{4}){5}$' THEN
    RAISE EXCEPTION 'Missing DRIFT activation code';
  END IF;
  IF second_code IS NULL OR second_code = first_code THEN
    RAISE EXCEPTION 'Activation codes must be unique';
  END IF;

  BEGIN
    UPDATE public.drift_entitlement_grants
    SET device_id = second_device
    WHERE user_id = '11111111-1111-4111-8111-111111111111';
  EXCEPTION WHEN check_violation THEN
    rejected := true;
  END;
  IF NOT rejected THEN
    RAISE EXCEPTION 'Entitlement device rebinding unexpectedly succeeded';
  END IF;

  rejected := false;
  BEGIN
    UPDATE public.drift_devices SET revoked_at = now() WHERE id = first_device;
    UPDATE public.drift_devices SET revoked_at = null WHERE id = first_device;
  EXCEPTION WHEN check_violation THEN
    rejected := true;
  END;
  IF NOT rejected THEN
    RAISE EXCEPTION 'Device reactivation unexpectedly succeeded';
  END IF;
END;
$$;
SQL

# Manual Device ID lookup is rate limited by a server-side IP hash.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $$
DECLARE
  attempt integer;
  allowed boolean;
BEGIN
  FOR attempt IN 1..20 LOOP
    SELECT public.allow_drift_pairing_attempt(repeat('a', 64)) INTO allowed;
    IF NOT allowed THEN
      RAISE EXCEPTION 'Activation rate limit triggered before the configured threshold';
    END IF;
  END LOOP;
  SELECT public.allow_drift_pairing_attempt(repeat('a', 64)) INTO allowed;
  IF allowed THEN
    RAISE EXCEPTION 'Activation rate limit did not reject the next request';
  END IF;
END;
$$;
SQL

# Paid purchases may progress to refund/dispute, but terminal states cannot reactivate.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $$
DECLARE
  purchase_id uuid;
  rejected boolean := false;
BEGIN
  INSERT INTO public.drift_website_purchases (
    provider, provider_checkout_id, device_id, product_key, status
  ) VALUES (
    'stripe',
    'cs_test_drift_licence_binding',
    (SELECT id FROM public.drift_devices WHERE user_id = '11111111-1111-4111-8111-111111111111'),
    'drift_premium_yearly',
    'pending'
  ) RETURNING id INTO purchase_id;

  UPDATE public.drift_website_purchases SET status = 'paid' WHERE id = purchase_id;
  UPDATE public.drift_website_purchases SET status = 'refunded' WHERE id = purchase_id;

  BEGIN
    UPDATE public.drift_website_purchases SET status = 'paid' WHERE id = purchase_id;
  EXCEPTION WHEN check_violation THEN
    rejected := true;
  END;
  IF NOT rejected THEN
    RAISE EXCEPTION 'Refunded purchase was unexpectedly reactivated';
  END IF;
END;
$$;
SQL

# First registration grants one seven-day free trial per registered device.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $trial$
DECLARE
  target_device uuid;
  first_trial public.drift_entitlement_grants;
  second_trial public.drift_entitlement_grants;
BEGIN
  SELECT id INTO target_device
  FROM public.drift_devices
  WHERE user_id = '22222222-2222-4222-8222-222222222222';

  first_trial := public.grant_drift_device_trial(target_device);
  second_trial := public.grant_drift_device_trial(target_device);

  IF first_trial.id IS NULL OR first_trial.id <> second_trial.id THEN
    RAISE EXCEPTION 'Device trial was not issued idempotently';
  END IF;
  IF first_trial.entitlement_type <> 'FREE_TRIAL'
     OR first_trial.product_key <> 'drift_trial_7d'
     OR first_trial.source_store <> 'backend'
     OR first_trial.status <> 'active' THEN
    RAISE EXCEPTION 'Device trial has incorrect entitlement metadata';
  END IF;
  IF first_trial.expires_at <> first_trial.starts_at + interval '168 hours' THEN
    RAISE EXCEPTION 'Device trial does not expire after 168 hours';
  END IF;
  IF (
    SELECT count(*) FROM public.drift_entitlement_grants
    WHERE device_id = target_device AND entitlement_type = 'FREE_TRIAL'
  ) <> 1 THEN
    RAISE EXCEPTION 'Device received more than one free trial';
  END IF;
END;
$trial$;
SQL

# A verified website payment creates a Premium grant on exactly the paired device.
# A later refund/dispute revokes that grant; stale paid events cannot reactivate it.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $drift$
DECLARE
  target_device uuid;
  pairing_id uuid;
  purchase_id uuid;
  grant_status text;
  grant_revoked_at timestamptz;
  pairing_redeemed_at timestamptz;
  result jsonb;
BEGIN
  SELECT id INTO target_device
  FROM public.drift_devices
  WHERE user_id = '11111111-1111-4111-8111-111111111111';

  INSERT INTO public.drift_pairing_sessions (
    token_hash, device_id, expires_at
  ) VALUES (
    repeat('b', 64), target_device, now() + interval '10 minutes'
  ) RETURNING id INTO pairing_id;

  INSERT INTO public.drift_website_purchases (
    provider, provider_checkout_id, device_id, pairing_session_id,
    product_key, status
  ) VALUES (
    'stripe', 'cs_test_verified_website_payment', target_device, pairing_id,
    'drift_premium_yearly', 'pending'
  ) RETURNING id INTO purchase_id;

  result := public.apply_drift_website_purchase_event(
    'cs_test_verified_website_payment',
    'pi_test_verified_website_payment',
    'cus_test_verified_website_payment',
    'sub_test_verified_website_payment',
    'active',
    now() + interval '1 year',
    'paid',
    now()
  );

  IF result->>'status' <> 'active' THEN
    RAISE EXCEPTION 'Verified payment did not activate the entitlement';
  END IF;

  SELECT status, revoked_at
    INTO grant_status, grant_revoked_at
    FROM public.drift_entitlement_grants
    WHERE device_id = target_device
      AND source_store = 'website'
      AND external_transaction_id = 'stripe-subscription:sub_test_verified_website_payment';

  IF grant_status <> 'active' OR grant_revoked_at IS NOT NULL THEN
    RAISE EXCEPTION 'Website Premium grant is not active on the paired device';
  END IF;

  SELECT redeemed_at INTO pairing_redeemed_at
  FROM public.drift_pairing_sessions WHERE id = pairing_id;
  IF pairing_redeemed_at IS NULL THEN
    RAISE EXCEPTION 'Successful payment did not redeem its pairing session';
  END IF;

  result := public.apply_drift_website_purchase_event(
    'cs_test_verified_website_payment',
    'pi_test_verified_website_payment',
    'cus_test_verified_website_payment',
    'sub_test_verified_website_payment',
    'active',
    now() + interval '1 year',
    'disputed',
    now() + interval '1 minute'
  );

  SELECT status, revoked_at
    INTO grant_status, grant_revoked_at
    FROM public.drift_entitlement_grants
    WHERE device_id = target_device
      AND source_store = 'website'
      AND external_transaction_id = 'stripe-subscription:sub_test_verified_website_payment';

  IF grant_status <> 'revoked' OR grant_revoked_at IS NULL THEN
    RAISE EXCEPTION 'Disputed website payment did not revoke Premium';
  END IF;

  result := public.apply_drift_website_purchase_event(
    'cs_test_verified_website_payment',
    'pi_test_verified_website_payment',
    'cus_test_verified_website_payment',
    'sub_test_verified_website_payment',
    'active',
    now() + interval '1 year',
    'paid',
    now()
  );

  IF result->>'status' <> 'stale_event_ignored' THEN
    RAISE EXCEPTION 'A stale payment event was not ignored';
  END IF;

  SELECT status INTO grant_status
  FROM public.drift_entitlement_grants
  WHERE device_id = target_device
    AND source_store = 'website'
    AND external_transaction_id = 'stripe-subscription:sub_test_verified_website_payment';
  IF grant_status <> 'revoked' THEN
    RAISE EXCEPTION 'A stale paid event reactivated a disputed licence';
  END IF;
END;
$drift$;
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
  IF (SELECT count(*) FROM public.drift_entitlement_grants) <> 2 THEN
    RAISE EXCEPTION 'RLS did not isolate entitlement rows by user';
  END IF;
END;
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
if psql -v ON_ERROR_STOP=1 -c "SET ROLE authenticated; SELECT * FROM public.drift_website_purchases;" >/dev/null 2>&1; then
  echo "Authenticated role unexpectedly read website purchase data."
  exit 1
fi
if psql -v ON_ERROR_STOP=1 -c "SET ROLE authenticated; SELECT * FROM public.drift_pairing_sessions;" >/dev/null 2>&1; then
  echo "Authenticated role unexpectedly read pairing tokens."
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
END;
$$;
ROLLBACK;
SQL


# Canceling yearly renewal preserves Premium only through the already-paid period.
psql -v ON_ERROR_STOP=1 <<'SQL'
DO $cancellation$
DECLARE
  target_device uuid;
  purchase_id uuid;
  result jsonb;
  grant_status text;
  grant_expiry timestamptz;
BEGIN
  SELECT id INTO target_device
  FROM public.drift_devices
  WHERE user_id = '22222222-2222-4222-8222-222222222222';

  INSERT INTO public.drift_website_purchases (
    provider, provider_checkout_id, device_id, product_key, status
  ) VALUES (
    'stripe',
    'cs_test_cancel_at_period_end',
    target_device,
    'drift_premium_yearly',
    'pending'
  ) RETURNING id INTO purchase_id;

  -- Stripe's canceled status can still have a future current_period_end.
  result := public.apply_drift_website_purchase_event(
    'cs_test_cancel_at_period_end',
    'pi_test_cancel_at_period_end',
    'cus_test_cancel_at_period_end',
    'sub_test_cancel_at_period_end',
    'canceled',
    now() + interval '14 days',
    'paid',
    now()
  );
  IF result->>'status' <> 'active' THEN
    RAISE EXCEPTION 'Cancellation removed access before the paid period ended';
  END IF;

  SELECT status, expires_at INTO grant_status, grant_expiry
  FROM public.drift_entitlement_grants
  WHERE device_id = target_device
    AND source_store = 'website'
    AND external_transaction_id = 'stripe-subscription:sub_test_cancel_at_period_end';
  IF grant_status <> 'active' OR grant_expiry <= now() + interval '13 days' THEN
    RAISE EXCEPTION 'Canceled subscription did not retain access through its paid period';
  END IF;

  -- Once the verified paid period has ended, the same cancellation expires access.
  result := public.apply_drift_website_purchase_event(
    'cs_test_cancel_at_period_end',
    'pi_test_cancel_at_period_end',
    'cus_test_cancel_at_period_end',
    'sub_test_cancel_at_period_end',
    'canceled',
    now() - interval '1 second',
    'paid',
    now() + interval '1 minute'
  );
  IF result->>'status' <> 'expired' THEN
    RAISE EXCEPTION 'Canceled subscription remained active beyond its paid period';
  END IF;

  SELECT status INTO grant_status
  FROM public.drift_entitlement_grants
  WHERE device_id = target_device
    AND source_store = 'website'
    AND external_transaction_id = 'stripe-subscription:sub_test_cancel_at_period_end';
  IF grant_status <> 'expired' THEN
    RAISE EXCEPTION 'Expired paid period did not revoke the active entitlement state';
  END IF;
END;
$cancellation$;
SQL
