-- RECOVERED FROM PRODUCTION supabase_migrations.schema_migrations
-- Version: 20261225172157
-- Name: 20261225210000_telegram_webhook_idempotency
-- Recovery only: do not apply blindly. Review dependencies and compare with current branch first.

create table if not exists public.telegram_processed_updates (
 update_id bigint primary key, processed_at timestamptz not null default now()
);
alter table public.telegram_processed_updates enable row level security;
revoke all on public.telegram_processed_updates from public, anon, authenticated;
grant all on public.telegram_processed_updates to service_role;
create or replace function public.claim_telegram_update(p_update_id bigint)
returns boolean language plpgsql security definer set search_path = '' as $$
begin
 if coalesce(auth.role(), '') <> 'service_role' then raise exception 'service role required' using errcode = '42501'; end if;
 if p_update_id is null or p_update_id <= 0 then return false; end if;
 insert into public.telegram_processed_updates(update_id) values (p_update_id) on conflict (update_id) do nothing;
 return found;
end; $$;
revoke all on function public.claim_telegram_update(bigint) from public, anon, authenticated;
grant execute on function public.claim_telegram_update(bigint) to service_role;
