-- Preserve Premium access until the end of the already-paid billing period
-- when a customer cancels yearly renewal. A cancellation is not an immediate refund.
create or replace function public.apply_drift_website_purchase_event(
  p_checkout_id text,
  p_payment_id text,
  p_customer_id text,
  p_subscription_id text,
  p_subscription_status text,
  p_period_end timestamptz,
  p_purchase_status text,
  p_event_created_at timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  purchase_row public.drift_website_purchases%rowtype;
  account_id uuid;
  entitlement_key text;
  entitlement_kind text;
  transaction_key text;
  new_status text;
begin
  if p_purchase_status not in ('paid', 'failed', 'refunded', 'disputed') then
    raise exception 'invalid_purchase_status';
  end if;

  select * into purchase_row
  from public.drift_website_purchases
  where (p_checkout_id is not null and provider_checkout_id = p_checkout_id)
     or (p_subscription_id is not null and provider_subscription_id = p_subscription_id)
     or (p_payment_id is not null and provider_payment_id = p_payment_id)
  order by created_at desc
  limit 1
  for update;

  if not found then
    raise exception 'website_purchase_not_found';
  end if;

  if p_event_created_at is not null
     and purchase_row.provider_event_created_at is not null
     and p_event_created_at < purchase_row.provider_event_created_at then
    return jsonb_build_object(
      'purchaseId', purchase_row.id,
      'deviceId', purchase_row.device_id,
      'status', 'stale_event_ignored'
    );
  end if;

  -- Refunds and disputes are terminal; delayed checkout or subscription events
  -- must never reactivate a refunded/disputed device licence.
  if purchase_row.status in ('refunded', 'disputed') then
    return jsonb_build_object(
      'purchaseId', purchase_row.id,
      'deviceId', purchase_row.device_id,
      'status', purchase_row.status
    );
  end if;
  if purchase_row.status = 'paid' and p_purchase_status = 'failed' then
    return jsonb_build_object(
      'purchaseId', purchase_row.id,
      'deviceId', purchase_row.device_id,
      'status', purchase_row.status
    );
  end if;

  select user_id into account_id
  from public.drift_devices
  where id = purchase_row.device_id and revoked_at is null;
  if account_id is null then
    raise exception 'purchase_device_unavailable';
  end if;

  update public.drift_website_purchases
  set status = p_purchase_status,
      provider_payment_id = coalesce(provider_payment_id, p_payment_id),
      provider_customer_id = coalesce(p_customer_id, provider_customer_id),
      provider_subscription_id = coalesce(p_subscription_id, provider_subscription_id),
      subscription_status = coalesce(p_subscription_status, subscription_status),
      current_period_end = coalesce(p_period_end, current_period_end),
      provider_event_created_at = coalesce(p_event_created_at, provider_event_created_at),
      purchased_at = case when p_purchase_status = 'paid' then coalesce(purchased_at, now()) else purchased_at end,
      updated_at = now()
  where id = purchase_row.id;

  if p_purchase_status = 'failed' then
    return jsonb_build_object(
      'purchaseId', purchase_row.id,
      'deviceId', purchase_row.device_id,
      'status', 'failed'
    );
  end if;

  entitlement_key := purchase_row.product_key;
  entitlement_kind := case
    when entitlement_key = 'drift_premium_yearly' then 'PREMIUM_YEARLY'
    else 'PREMIUM_LIFETIME'
  end;
  transaction_key := case
    when entitlement_kind = 'PREMIUM_YEARLY' then
      'stripe-subscription:' || coalesce(p_subscription_id, purchase_row.provider_subscription_id, purchase_row.provider_checkout_id)
    else
      'stripe-payment:' || coalesce(p_payment_id, purchase_row.provider_payment_id, purchase_row.provider_checkout_id)
  end;

  new_status := case
    when p_purchase_status = 'paid' and p_subscription_status in ('past_due', 'unpaid') then 'billing_retry'
    -- Stripe marks a subscription canceled when its paid term ends. Retain
    -- access only when a verified paid period end is still in the future.
    when p_purchase_status = 'paid'
      and p_subscription_status = 'canceled'
      and entitlement_kind = 'PREMIUM_YEARLY'
      and p_period_end > now() then 'active'
    when p_purchase_status = 'paid' and p_subscription_status in ('canceled', 'incomplete_expired', 'paused') then 'expired'
    when p_purchase_status = 'paid' and p_subscription_status = 'incomplete' then 'pending'
    when p_purchase_status = 'paid' then 'active'
    when p_purchase_status in ('refunded', 'disputed', 'failed') then 'revoked'
    else 'pending'
  end;

  insert into public.drift_entitlement_grants (
    user_id, device_id, entitlement_type, status, source_store, product_key,
    starts_at, expires_at, verified_at, revoked_at, external_transaction_id
  ) values (
    account_id,
    purchase_row.device_id,
    entitlement_kind,
    new_status,
    'website',
    entitlement_key,
    coalesce(purchase_row.purchased_at, now()),
    case
      when entitlement_kind = 'PREMIUM_LIFETIME' then null
      else coalesce(p_period_end, purchase_row.current_period_end, now())
    end,
    now(),
    case when new_status = 'revoked' then now() else null end,
    transaction_key
  )
  on conflict (source_store, external_transaction_id)
  do update set
    status = excluded.status,
    expires_at = excluded.expires_at,
    verified_at = now(),
    revoked_at = excluded.revoked_at,
    updated_at = now()
  where drift_entitlement_grants.device_id = excluded.device_id;

  if new_status in ('active', 'billing_retry') and purchase_row.pairing_session_id is not null then
    update public.drift_pairing_sessions
    set redeemed_at = coalesce(redeemed_at, now())
    where id = purchase_row.pairing_session_id;
  end if;

  return jsonb_build_object(
    'purchaseId', purchase_row.id,
    'deviceId', purchase_row.device_id,
    'entitlementType', entitlement_kind,
    'status', new_status
  );
end;
$$;

revoke all on function public.apply_drift_website_purchase_event(text,text,text,text,text,timestamptz,text,timestamptz) from public, anon, authenticated;
grant execute on function public.apply_drift_website_purchase_event(text,text,text,text,text,timestamptz,text,timestamptz) to service_role;
