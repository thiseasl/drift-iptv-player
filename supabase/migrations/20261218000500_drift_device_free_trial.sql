-- Preserve the previously approved seven-day free DRIFT Premium trial.
-- The trial is issued once per registered device, by the trusted backend only.

create unique index if not exists drift_entitlement_grants_trial_device_uidx
  on public.drift_entitlement_grants (device_id)
  where entitlement_type = 'FREE_TRIAL';

create or replace function public.grant_drift_device_trial(p_device_id uuid)
returns public.drift_entitlement_grants
language plpgsql
security definer
set search_path = public, pg_temp
as $trial$
declare
  registered_user uuid;
  trial_grant public.drift_entitlement_grants;
begin
  select user_id
    into registered_user
    from public.drift_devices
    where id = p_device_id
      and revoked_at is null
    for update;

  if registered_user is null then
    raise exception 'active_device_not_found'
      using errcode = 'P0002';
  end if;

  insert into public.drift_entitlement_grants (
    user_id,
    device_id,
    entitlement_type,
    status,
    source_store,
    product_key,
    starts_at,
    expires_at,
    verified_at
  ) values (
    registered_user,
    p_device_id,
    'FREE_TRIAL',
    'active',
    'backend',
    'drift_trial_7d',
    now(),
    now() + interval '7 days',
    now()
  )
  on conflict (device_id) where entitlement_type = 'FREE_TRIAL'
  do nothing;

  select *
    into trial_grant
    from public.drift_entitlement_grants
    where device_id = p_device_id
      and entitlement_type = 'FREE_TRIAL';

  return trial_grant;
end;
$trial$;

revoke all on function public.grant_drift_device_trial(uuid) from public, anon, authenticated;
grant execute on function public.grant_drift_device_trial(uuid) to service_role;
