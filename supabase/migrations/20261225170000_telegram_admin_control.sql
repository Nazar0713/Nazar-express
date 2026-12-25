create table if not exists public.telegram_bot_settings (
  id boolean primary key default true check (id = true),
  notify_new_order boolean not null default true,
  notify_courier_assigned boolean not null default true,
  notify_order_completed boolean not null default true,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
create table if not exists public.telegram_bot_admin_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id),
  action text not null,
  success boolean not null default false,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.telegram_bot_settings enable row level security;
alter table public.telegram_bot_admin_logs enable row level security;
revoke all on public.telegram_bot_settings, public.telegram_bot_admin_logs from anon, authenticated;
grant select, insert, update on public.telegram_bot_settings to service_role;
grant select, insert on public.telegram_bot_admin_logs to service_role;
insert into public.telegram_bot_settings(id) values (true) on conflict (id) do nothing;
