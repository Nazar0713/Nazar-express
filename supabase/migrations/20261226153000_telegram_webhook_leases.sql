-- Durable Telegram webhook claims with expiring leases.
-- Prerequisite: the Telegram idempotency migration must already have created
-- public.telegram_processed_updates and the auth.role() helper must be available.

alter table public.telegram_processed_updates
  add column if not exists status text not null default 'processed',
  add column if not exists claim_token uuid,
  add column if not exists claimed_at timestamptz,
  add column if not exists lease_expires_at timestamptz,
  add column if not exists attempt_count integer not null default 0,
  add column if not exists completed_at timestamptz default now();

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.telegram_processed_updates'::regclass
      and conname = 'telegram_processed_updates_status_check'
  ) then
    alter table public.telegram_processed_updates
      add constraint telegram_processed_updates_status_check
      check (status in ('processing', 'processed'));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.telegram_processed_updates'::regclass
      and conname = 'telegram_processed_updates_processing_lease_check'
  ) then
    alter table public.telegram_processed_updates
      add constraint telegram_processed_updates_processing_lease_check
      check (
        status <> 'processing'
        or (claim_token is not null and lease_expires_at is not null)
      );
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.telegram_processed_updates'::regclass
      and conname = 'telegram_processed_updates_attempt_count_check'
  ) then
    alter table public.telegram_processed_updates
      add constraint telegram_processed_updates_attempt_count_check
      check (attempt_count >= 0);
  end if;
end;
$$;

-- Existing rows represent updates already acknowledged by the legacy handler.
-- Keep them processed; only new v2 claims enter the processing state.
update public.telegram_processed_updates
set completed_at = coalesce(completed_at, processed_at)
where status = 'processed' and completed_at is null;

create index if not exists telegram_processed_updates_expired_lease_idx
  on public.telegram_processed_updates (lease_expires_at)
  where status = 'processing';

create or replace function public.claim_telegram_update_v2(p_update_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_claim_token uuid := gen_random_uuid();
  v_existing_status text;
  v_claimed boolean := false;
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  if p_update_id is null or p_update_id <= 0 then
    return jsonb_build_object('status', 'invalid');
  end if;

  insert into public.telegram_processed_updates (
    update_id, status, claim_token, claimed_at, lease_expires_at,
    attempt_count, completed_at
  )
  values (
    p_update_id, 'processing', v_claim_token, now(),
    now() + interval '10 minutes', 1, null
  )
  on conflict (update_id) do update
    set status = 'processing',
        claim_token = excluded.claim_token,
        claimed_at = now(),
        lease_expires_at = now() + interval '10 minutes',
        attempt_count = public.telegram_processed_updates.attempt_count + 1,
        completed_at = null
    where public.telegram_processed_updates.status = 'processing'
      and public.telegram_processed_updates.lease_expires_at <= now()
  returning true into v_claimed;

  if coalesce(v_claimed, false) then
    return jsonb_build_object(
      'status', 'claimed',
      'claim_token', v_claim_token
    );
  end if;

  select status
    into v_existing_status
  from public.telegram_processed_updates
  where update_id = p_update_id;

  if not found then
    return jsonb_build_object('status', 'busy');
  end if;

  if v_existing_status = 'processed' then
    return jsonb_build_object('status', 'processed');
  end if;

  return jsonb_build_object('status', 'busy');
end;
$function$;

create or replace function public.complete_telegram_update_v2(
  p_update_id bigint,
  p_claim_token uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  if p_update_id is null or p_update_id <= 0 or p_claim_token is null then
    return false;
  end if;

  update public.telegram_processed_updates
  set status = 'processed',
      completed_at = now(),
      claim_token = null,
      lease_expires_at = null
  where update_id = p_update_id
    and status = 'processing'
    and claim_token = p_claim_token;

  return found;
end;
$function$;

create or replace function public.release_telegram_update_v2(
  p_update_id bigint,
  p_claim_token uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  if p_update_id is null or p_update_id <= 0 or p_claim_token is null then
    return false;
  end if;

  -- Keep the claim row. If this RPC fails, the original 10-minute lease
  -- still expires and the next retry can reclaim it safely.
  update public.telegram_processed_updates
  set lease_expires_at = now()
  where update_id = p_update_id
    and status = 'processing'
    and claim_token = p_claim_token;

  return found;
end;
$function$;

revoke all on function public.claim_telegram_update_v2(bigint) from public, anon, authenticated;
revoke all on function public.complete_telegram_update_v2(bigint, uuid) from public, anon, authenticated;
revoke all on function public.release_telegram_update_v2(bigint, uuid) from public, anon, authenticated;
grant execute on function public.claim_telegram_update_v2(bigint) to service_role;
grant execute on function public.complete_telegram_update_v2(bigint, uuid) to service_role;
grant execute on function public.release_telegram_update_v2(bigint, uuid) to service_role;
