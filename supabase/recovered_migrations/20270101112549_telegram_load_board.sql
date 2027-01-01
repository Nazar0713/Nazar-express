-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations.statements[1]
-- Version: 20270101112549
-- Name: telegram_load_board
-- Recovery archive only. Do not apply blindly.

create table public.board_users(chat_id bigint primary key, state text, vehicle text, from_region text, to_region text, phone text, updated_at timestamptz not null default now());
create table public.board_loads(id bigserial primary key, owner_chat bigint not null, body text not null, from_region text, status text not null default 'open', taken_by bigint, closed_by bigint[] not null default '{}', reported_by bigint[] not null default '{}', created_at timestamptz not null default now());
alter table public.board_users enable row level security;
alter table public.board_loads enable row level security;
revoke all on public.board_users, public.board_loads from anon, authenticated;