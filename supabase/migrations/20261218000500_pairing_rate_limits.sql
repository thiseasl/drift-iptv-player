-- Rate-limit manual activation-code lookups to reduce device-ID enumeration.
create table if not exists public.drift_pairing_attempts (
  id bigserial primary key,
  ip_hash text not null,
  attempted_at timestamptz not null default now()
);

create index if not exists drift_pairing_attempts_ip_time_idx
  on public.drift_pairing_attempts (ip_hash, attempted_at desc);

alter table public.drift_pairing_attempts enable row level security;
revoke all on public.drift_pairing_attempts from anon, authenticated;
grant all on public.drift_pairing_attempts to service_role;
grant usage, select on sequence public.drift_pairing_attempts_id_seq to service_role;

create or replace function public.allow_drift_pairing_attempt(p_ip_hash text)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  attempt_count integer;
begin
  if p_ip_hash is null or length(p_ip_hash) <> 64 then
    return false;
  end if;
  perform pg_advisory_xact_lock(hashtext(p_ip_hash));
  delete from public.drift_pairing_attempts
  where attempted_at < now() - interval '1 hour';
  select count(*) into attempt_count
  from public.drift_pairing_attempts
  where ip_hash = p_ip_hash
    and attempted_at >= now() - interval '10 minutes';
  if attempt_count >= 20 then
    return false;
  end if;
  insert into public.drift_pairing_attempts (ip_hash) values (p_ip_hash);
  return true;
end;
$$;

revoke all on function public.allow_drift_pairing_attempt(text) from public, anon, authenticated;
grant execute on function public.allow_drift_pairing_attempt(text) to service_role;
