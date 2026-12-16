-- DRIFT entitlement service foundation.
-- All writes are performed by trusted Edge Functions using the service role.
-- Client applications may only read their own device and entitlement metadata.

create extension if not exists pgcrypto;

create table if not exists public.drift_devices (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    installation_id uuid not null,
    platform text not null check (platform in (
        'android', 'android_tv', 'fire_tv_android', 'fire_tv_vega',
        'ios', 'ipados', 'tvos', 'tizen', 'webos', 'roku', 'vidaa', 'windows'
    )),
    device_name text,
    app_version text,
    first_seen_at timestamptz not null default now(),
    last_seen_at timestamptz not null default now(),
    revoked_at timestamptz,
    unique (user_id, installation_id)
);

create index if not exists drift_devices_user_active_idx
    on public.drift_devices (user_id, last_seen_at desc)
    where revoked_at is null;

create table if not exists public.drift_entitlement_grants (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    entitlement_type text not null check (entitlement_type in (
        'FREE_TRIAL', 'PREMIUM_YEARLY', 'PREMIUM_LIFETIME'
    )),
    status text not null check (status in (
        'pending', 'active', 'grace_period', 'billing_retry',
        'expired', 'refunded', 'revoked'
    )),
    source_store text not null check (source_store in (
        'backend', 'apple', 'google_play', 'amazon'
    )),
    product_key text not null check (product_key in (
        'drift_trial_7d', 'drift_premium_yearly', 'drift_premium_lifetime'
    )),
    starts_at timestamptz not null,
    expires_at timestamptz,
    verified_at timestamptz,
    revoked_at timestamptz,
    external_transaction_id text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    check (
        (entitlement_type = 'PREMIUM_LIFETIME' and expires_at is null)
        or (entitlement_type in ('FREE_TRIAL', 'PREMIUM_YEARLY') and expires_at is not null)
    ),
    check (
        (entitlement_type = 'FREE_TRIAL' and product_key = 'drift_trial_7d' and source_store = 'backend')
        or (entitlement_type = 'PREMIUM_YEARLY' and product_key = 'drift_premium_yearly' and source_store <> 'backend')
        or (entitlement_type = 'PREMIUM_LIFETIME' and product_key = 'drift_premium_lifetime' and source_store <> 'backend')
    ),
    check (
        (source_store = 'backend' and external_transaction_id is null)
        or (source_store <> 'backend' and external_transaction_id is not null)
    ),
    check (
        status not in ('active', 'grace_period', 'billing_retry')
        or verified_at is not null
    ),
    unique (source_store, external_transaction_id)
);

create index if not exists drift_entitlement_grants_user_idx
    on public.drift_entitlement_grants (user_id, starts_at desc);

create table if not exists public.drift_purchase_transactions (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    source_store text not null check (source_store in ('apple', 'google_play', 'amazon')),
    product_key text not null check (product_key in ('drift_premium_yearly', 'drift_premium_lifetime')),
    store_product_id text not null,
    transaction_id text not null,
    original_transaction_id text,
    purchase_token_sha256 text,
    purchase_token_ciphertext text,
    purchase_token_iv text,
    encryption_key_version integer,
    purchased_at timestamptz,
    expires_at timestamptz,
    last_verified_at timestamptz,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (source_store, transaction_id),
    check (
        (purchase_token_ciphertext is null and purchase_token_iv is null and encryption_key_version is null)
        or
        (purchase_token_ciphertext is not null and purchase_token_iv is not null and encryption_key_version is not null)
    )
);

create index if not exists drift_purchase_transactions_user_idx
    on public.drift_purchase_transactions (user_id, created_at desc);

create table if not exists public.drift_entitlement_events (
    id uuid primary key default gen_random_uuid(),
    source_store text not null check (source_store in ('apple', 'google_play', 'amazon', 'backend')),
    external_event_id text not null,
    event_type text not null,
    user_id uuid references auth.users(id) on delete set null,
    transaction_id text,
    processed_at timestamptz,
    processing_error text,
    received_at timestamptz not null default now(),
    unique (source_store, external_event_id)
);

create index if not exists drift_entitlement_events_unprocessed_idx
    on public.drift_entitlement_events (received_at)
    where processed_at is null;

alter table public.drift_devices enable row level security;
alter table public.drift_entitlement_grants enable row level security;
alter table public.drift_purchase_transactions enable row level security;
alter table public.drift_entitlement_events enable row level security;

drop policy if exists "Users can read their own devices" on public.drift_devices;
create policy "Users can read their own devices"
    on public.drift_devices for select to authenticated
    using (auth.uid() = user_id);

drop policy if exists "Users can read their own entitlement grants" on public.drift_entitlement_grants;
create policy "Users can read their own entitlement grants"
    on public.drift_entitlement_grants for select to authenticated
    using (auth.uid() = user_id);

-- Purchase tokens, transaction metadata and provider event data are never
-- directly exposed to client roles. Service-role Edge Functions bypass RLS.
revoke all on public.drift_purchase_transactions from anon, authenticated;
revoke all on public.drift_entitlement_events from anon, authenticated;
revoke insert, update, delete on public.drift_devices from anon, authenticated;
revoke insert, update, delete on public.drift_entitlement_grants from anon, authenticated;

grant select on public.drift_devices to authenticated;
grant select on public.drift_entitlement_grants to authenticated;

grant all on public.drift_devices to service_role;
grant all on public.drift_entitlement_grants to service_role;
grant all on public.drift_purchase_transactions to service_role;
grant all on public.drift_entitlement_events to service_role;
