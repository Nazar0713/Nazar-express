-- RECOVERED FROM PRODUCTION supabase_migrations.schema_migrations
-- Version: 20261225172152
-- Name: 20261225180000_telegram_account_linking
-- Recovery only: do not apply blindly. Review dependencies and compare with current branch first.

create table if not exists public.telegram_chat_links (
  user_id uuid primary key references auth.users(id) on delete cascade,
  telegram_chat_id bigint not null unique,
  linked_at timestamptz not null default now()
);
create table if not exists public.telegram_link_tokens (
  token_hash text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  expires_at timestamptz not null,
  consumed_at timestamptz,
  attempts integer not null default 0 check (attempts between 0 and 5),
  created_at timestamptz not null default now()
);
alter table public.telegram_chat_links enable row level security;
alter table public.telegram_link_tokens enable row level security;
revoke all on public.telegram_chat_links, public.telegram_link_tokens from anon, authenticated;
grant all on public.telegram_chat_links, public.telegram_link_tokens to service_role;
create or replace function public.consume_telegram_link_token(p_token_hash text, p_chat_id bigint)
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_token public.telegram_link_tokens%rowtype; v_existing_user uuid;
begin
 if coalesce(auth.role(), '') <> 'service_role' then raise exception 'service role required' using errcode = '42501'; end if;
 if p_token_hash is null or length(p_token_hash) <> 64 or p_chat_id is null or p_chat_id <= 0 then return false; end if;
 select * into v_token from public.telegram_link_tokens where token_hash = p_token_hash for update;
 if not found or v_token.consumed_at is not null or v_token.expires_at <= now() or v_token.attempts >= 5 then return false; end if;
 select user_id into v_existing_user from public.telegram_chat_links where telegram_chat_id = p_chat_id;
 if v_existing_user is not null and v_existing_user <> v_token.user_id then
  update public.telegram_link_tokens set attempts = attempts + 1 where token_hash = p_token_hash; return false;
 end if;
 insert into public.telegram_chat_links(user_id, telegram_chat_id, linked_at) values (v_token.user_id, p_chat_id, now())
 on conflict (user_id) do update set telegram_chat_id = excluded.telegram_chat_id, linked_at = now();
 update public.telegram_link_tokens set consumed_at = now() where token_hash = p_token_hash;
 delete from public.telegram_link_tokens where user_id = v_token.user_id and token_hash <> p_token_hash;
 return true;
exception when unique_violation then return false;
end; $$;
revoke all on function public.consume_telegram_link_token(text,bigint) from public, anon, authenticated;
grant execute on function public.consume_telegram_link_token(text,bigint) to service_role;
