-- Website-only DRIFT Premium purchases with permanent one-device binding.
-- A licence cannot be moved, reset, replaced, or re-bound after activation.

create extension if not exists pgcrypto;

alter table public.drift_devices
  add column if not exists activation_code text;

update public.drift_devices
set activation_code = (
  select 'DRFT-' || upper(
    substr(hex_code, 1, 4) || '-' || substr(hex_code, 5, 4) || '-' ||
    substr(hex_code, 9, 4) || '-' || substr(hex_code, 13, 4) || '-' ||
    substr(hex_code, 17, 4) || '-' || substr(hex_code, 21, 4)
  )
  from (select encode(gen_random_bytes(12), 'hex') as hex_code) generated
)
where activation_code is null;

alter table public.drift_devices
  alter column activation_code set default (
    'DRFT-' || upper(
      substr(encode(gen_random_bytes(12), 'hex'), 1, 4) || '-' ||
      substr(encode(gen_random_bytes(12), 'hex'), 5, 4) || '-' ||
      substr(encode(gen_random_bytes(12), 'hex'), 9, 4) || '-' ||
      substr(encode(gen_random_bytes(12), 'hex'), 13, 4) || '-' ||
      substr(encode(gen_random_bytes(12), 'hex'), 17, 4) || '-' ||
      substr(encode(gen_random_bytes(12), 'hex'), 21, 4)
    )
  );

alter table public.drift_devices
  alter column activation_code set not null;

create unique index if not exists drift_devices_activation_code_uidx
  on public.drift_devices (activation_code);

-- A revoked registration is terminal. Re-registering the same installation
-- must not silently reactivate it.
create or replace function public.prevent_drift_device_reactivation()
returns trigger
language plpgsql
as $$
begin
  if old.revoked_at is not null and new.revoked_at is null then
    raise exception 'device_registration_permanently_revoked'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists drift_device_no_reactivation on public.drift_devices;
create trigger drift_device_no_reactivation
before update on public.drift_devices
for each row execute function public.prevent_drift_device_reactivation();

-- Website becomes the only supported purchase source for new entitlements.
alter table public.drift_entitlement_grants
  drop constraint if exists drift_entitlement_grants_source_store_check;
alter table public.drift_entitlement_grants
  add constraint drift_entitlement_grants_source_store_check
  check (source_store in ('backend', 'apple', 'google_play', 'amazon', 'website'));

alter table public.drift_entitlement_grants
  drop constraint if exists drift_entitlement_grants_check1;
alter table public.drift_entitlement_grants
  drop constraint if exists drift_entitlement_grants_check2;
-- Preserve the expiry and verified-status checks. Replace only the product/source
-- and external-transaction consistency checks to admit verified website payments.
alter table public.drift_entitlement_grants
  add constraint drift_entitlement_grants_external_transaction_check
  check (
    (source_store = 'backend' and external_transaction_id is null)
    or
    (source_store in ('apple', 'google_play', 'amazon', 'website') and external_transaction_id is not null)
  );

alter table public.drift_entitlement_grants
  add constraint drift_entitlement_grants_product_source_check
  check (
    (entitlement_type = 'FREE_TRIAL' and product_key = 'drift_trial_7d' and source_store = 'backend')
    or
    (entitlement_type = 'PREMIUM_YEARLY' and product_key = 'drift_premium_yearly' and source_store in ('apple', 'google_play', 'amazon', 'website'))
    or
    (entitlement_type = 'PREMIUM_LIFETIME' and product_key = 'drift_premium_lifetime' and source_store in ('apple', 'google_play', 'amazon', 'website'))
  );

alter table public.drift_entitlement_grants
  add column if not exists device_id uuid references public.drift_devices(id) on delete restrict;

-- Paid grants must be bound to exactly one registered device.
alter table public.drift_entitlement_grants
  add constraint drift_paid_grant_requires_device
  check (
    entitlement_type not in ('PREMIUM_YEARLY', 'PREMIUM_LIFETIME')
    or device_id is not null
  ) not valid;

create unique index if not exists drift_entitlement_grants_purchase_device_uidx
  on public.drift_entitlement_grants (id, device_id);

create table if not exists public.drift_website_purchases (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  provider_checkout_id text not null unique,
  provider_payment_id text unique,
  device_id uuid not null references public.drift_devices(id) on delete restrict,
  product_key text not null check (product_key in ('drift_premium_yearly', 'drift_premium_lifetime')),
  status text not null check (status in ('pending', 'paid', 'failed', 'refunded', 'disputed')),
  purchased_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists drift_website_purchases_device_idx
  on public.drift_website_purchases (device_id, created_at desc);

alter table public.drift_website_purchases enable row level security;
revoke all on public.drift_website_purchases from anon, authenticated;
grant all on public.drift_website_purchases to service_role;

-- Purchase binding is immutable. A paid purchase cannot change device,
-- product, or payment identity. Status may advance for refund/dispute handling.
create or replace function public.prevent_drift_purchase_rebinding()
returns trigger
language plpgsql
as $$
begin
  if old.device_id <> new.device_id
     or old.product_key <> new.product_key
     or old.provider_checkout_id <> new.provider_checkout_id
     or old.pairing_session_id is distinct from new.pairing_session_id
     or (old.provider_payment_id is not null and old.provider_payment_id <> new.provider_payment_id) then
    raise exception 'drift_purchase_device_binding_is_immutable'
      using errcode = '23514';
  end if;
  if old.status in ('refunded', 'disputed')
     and new.status <> old.status then
    raise exception 'drift_purchase_terminal_status_cannot_be_reversed'
      using errcode = '23514';
  end if;
  if old.status = 'paid' and new.status in ('pending', 'failed') then
    raise exception 'drift_purchase_paid_status_cannot_be_reversed'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists drift_purchase_binding_immutable on public.drift_website_purchases;
create trigger drift_purchase_binding_immutable
before update on public.drift_website_purchases
for each row execute function public.prevent_drift_purchase_rebinding();

-- A grant can only be attached to a device belonging to the same account.
create or replace function public.validate_drift_grant_device_owner()
returns trigger
language plpgsql
as $function$
declare
  registered_user uuid;
  device_revoked_at timestamptz;
begin
  if new.device_id is null then
    return new;
  end if;
  select user_id, revoked_at
    into registered_user, device_revoked_at
    from public.drift_devices
    where id = new.device_id;
  if registered_user is null or registered_user <> new.user_id then
    raise exception 'entitlement_device_account_mismatch'
      using errcode = '23514';
  end if;
  if device_revoked_at is not null then
    raise exception 'cannot_activate_entitlement_on_revoked_device'
      using errcode = '23514';
  end if;
  return new;
end;
$function$;

drop trigger if exists drift_grant_device_owner on public.drift_entitlement_grants;
create trigger drift_grant_device_owner
before insert or update of device_id, user_id on public.drift_entitlement_grants
for each row execute function public.validate_drift_grant_device_owner();

-- Once a paid entitlement is attached to a device, the binding cannot change.
create or replace function public.prevent_drift_grant_rebinding()
returns trigger
language plpgsql
as $$
begin
  if old.device_id is not null and old.device_id is distinct from new.device_id then
    raise exception 'drift_entitlement_device_binding_is_immutable'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists drift_grant_binding_immutable on public.drift_entitlement_grants;
create trigger drift_grant_binding_immutable
before update on public.drift_entitlement_grants
for each row execute function public.prevent_drift_grant_rebinding();

create table if not exists public.drift_pairing_sessions (
  id uuid primary key default gen_random_uuid(),
  token_hash text not null unique,
  device_id uuid not null references public.drift_devices(id) on delete restrict,
  expires_at timestamptz not null,
  redeemed_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.drift_pairing_sessions enable row level security;
revoke all on public.drift_pairing_sessions from anon, authenticated;
grant all on public.drift_pairing_sessions to service_role;

create index if not exists drift_pairing_sessions_expiry_idx
  on public.drift_pairing_sessions (expires_at)
  where redeemed_at is null;

-- Prevent clients from creating or changing any purchase/entitlement records.
revoke all on public.drift_website_purchases from anon, authenticated;
revoke all on public.drift_pairing_sessions from anon, authenticated;
