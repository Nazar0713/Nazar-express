-- Phase 6: private Telegram account links and a retryable notification outbox.
-- No bot token or dispatch secret is stored in this migration.

create schema if not exists extensions;
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

alter table public.telegram_bot_settings
  add column if not exists notify_order_progress boolean not null default true;

create table if not exists public.telegram_notification_outbox (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending','processing','sent','failed','skipped')),
  attempts smallint not null default 0 check (attempts between 0 and 5),
  next_attempt_at timestamptz not null default now(),
  locked_at timestamptz,
  sent_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  unique (notification_id, recipient_id)
);

create index if not exists telegram_notification_outbox_due_idx
  on public.telegram_notification_outbox(next_attempt_at, created_at)
  where status in ('pending','processing');

-- A single wake-up row coalesces bursts of many courier notifications into one HTTP call.
create table if not exists public.telegram_dispatch_wakeups (
  id boolean primary key default true check (id = true),
  requested_at timestamptz not null default now()
);
alter table public.telegram_dispatch_wakeups enable row level security;
revoke all on public.telegram_dispatch_wakeups from public, anon, authenticated;
grant select, insert, update, delete on public.telegram_dispatch_wakeups to service_role;

alter table public.telegram_notification_outbox enable row level security;
revoke all on public.telegram_notification_outbox from public, anon, authenticated;
grant select, insert, update, delete on public.telegram_notification_outbox to service_role;

create or replace function public.enqueue_telegram_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
set row_security = off
as $$
declare
  v_settings public.telegram_bot_settings%rowtype;
  v_enabled boolean := false;
begin
  select * into v_settings
  from public.telegram_bot_settings
  where id = true;

  if new.notification_type = 'new_order' then
    v_enabled := coalesce(v_settings.notify_new_order, true);
  elsif new.notification_type = 'order_status' then
    if new.title = 'Kuryer biriktirildi' then
      v_enabled := coalesce(v_settings.notify_courier_assigned, true);
    elsif new.title = 'Buyurtma yetkazildi' then
      v_enabled := coalesce(v_settings.notify_order_completed, true);
    else
      v_enabled := coalesce(v_settings.notify_order_progress, true);
    end if;
  end if;

  if not v_enabled then return new; end if;
  if not exists (
    select 1 from public.telegram_chat_links l
    where l.user_id = new.recipient_id
  ) then return new; end if;

  insert into public.telegram_notification_outbox(notification_id, recipient_id)
  values (new.id, new.recipient_id)
  on conflict (notification_id, recipient_id) do nothing;

  return new;
end;
$$;

drop trigger if exists notifications_enqueue_telegram on public.notifications;
create trigger notifications_enqueue_telegram
after insert on public.notifications
for each row execute function public.enqueue_telegram_notification();

create or replace function public.claim_telegram_notification_batch(p_limit integer default 50)
returns table (
  id uuid,
  chat_id bigint,
  title text,
  body text,
  notification_type text
)
language plpgsql
security definer
set search_path = ''
set row_security = off
as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  update public.telegram_notification_outbox q
     set status = 'failed',
         locked_at = null,
         last_error = coalesce(q.last_error, 'Worker timed out after the final attempt')
   where q.status = 'processing'
     and q.attempts >= 5
     and q.locked_at < pg_catalog.now() - interval '10 minutes';

  return query
  with candidates as (
    select q.id
    from public.telegram_notification_outbox q
    where (
      (q.status = 'pending' and q.next_attempt_at <= pg_catalog.now())
      or (q.status = 'processing' and q.locked_at < pg_catalog.now() - interval '10 minutes')
    )
      and q.attempts < 5
    order by q.created_at
    for update skip locked
    limit greatest(1, least(coalesce(p_limit, 50), 100))
  ),
  claimed as (
    update public.telegram_notification_outbox q
       set status = 'processing',
           attempts = q.attempts + 1,
           locked_at = pg_catalog.now()
      from candidates c
     where q.id = c.id
    returning q.id, q.notification_id, q.recipient_id
  )
  select
    c.id,
    l.telegram_chat_id,
    n.title,
    n.body,
    n.notification_type
  from claimed c
  join public.notifications n on n.id = c.notification_id
  left join public.telegram_chat_links l on l.user_id = c.recipient_id;
end;
$$;

create or replace function public.finish_telegram_notification(
  p_id uuid,
  p_success boolean,
  p_error text default null
)
returns void
language plpgsql
security definer
set search_path = ''
set row_security = off
as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  update public.telegram_notification_outbox q
     set status = case
           when p_success then 'sent'
           when coalesce(p_error, '') like 'SKIP:%' then 'skipped'
           when q.attempts >= 5 then 'failed'
           else 'pending'
         end,
         sent_at = case when p_success then pg_catalog.now() else null end,
         next_attempt_at = case
           when p_success or q.attempts >= 5 then q.next_attempt_at
           else pg_catalog.now() + make_interval(secs =>
             least(3600, (60 * power(2, greatest(q.attempts - 1, 0)))::integer))
         end,
         last_error = case when p_success then null else left(coalesce(p_error, 'Telegram delivery failed'), 500) end,
         locked_at = null
   where q.id = p_id and q.status = 'processing';

  if not found then
    raise exception 'Notification delivery job not found or not processing';
  end if;
end;
$$;

revoke all on function public.enqueue_telegram_notification() from public, anon, authenticated;
revoke all on function public.claim_telegram_notification_batch(integer) from public, anon, authenticated;
revoke all on function public.finish_telegram_notification(uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.claim_telegram_notification_batch(integer) to service_role;
grant execute on function public.finish_telegram_notification(uuid, boolean, text) to service_role;

-- Wake the Edge Function immediately when a notification is queued.
-- The secret is kept in Vault and is never embedded in migration text.
create or replace function public.wake_telegram_dispatcher()
returns trigger
language plpgsql
security definer
set search_path = ''
set row_security = off
as $$
declare
  v_secret text;
begin
  insert into public.telegram_dispatch_wakeups(id, requested_at)
  values (true, pg_catalog.now())
  on conflict (id) do nothing;

  -- Only the transaction that creates the wake-up row sends the HTTP request.
  if not found then return new; end if;

  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'telegram_dispatch_secret'
  limit 1;

  if v_secret is not null then
    perform net.http_post(
      url := 'https://gngzbkqmgmouelsvtjqo.supabase.co/functions/v1/telegram-dispatch',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-dispatch-secret', v_secret
      ),
      body := jsonb_build_object('source', 'notification_trigger'),
      timeout_milliseconds := 5000
    );
  end if;
  return new;
end;
$$;

drop trigger if exists telegram_outbox_wake_dispatcher on public.telegram_notification_outbox;
create trigger telegram_outbox_wake_dispatcher
after insert on public.telegram_notification_outbox
for each row execute function public.wake_telegram_dispatcher();

revoke all on function public.wake_telegram_dispatcher() from public, anon, authenticated;
