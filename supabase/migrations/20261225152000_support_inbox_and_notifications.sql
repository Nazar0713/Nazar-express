-- Phase 6: secure in-app support conversations and support-message notifications.
-- No external provider secrets are stored in the database.

create table if not exists public.support_threads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null check (char_length(btrim(subject)) between 3 and 120),
  status text not null default 'open' check (status in ('open','closed')),
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now()
);

create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.support_threads(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default pg_catalog.now(),
  read_at timestamptz
);

create index if not exists support_threads_user_updated_idx
  on public.support_threads(user_id, updated_at desc);
create index if not exists support_threads_status_updated_idx
  on public.support_threads(status, updated_at desc);
create index if not exists support_messages_thread_created_idx
  on public.support_messages(thread_id, created_at asc);
create index if not exists notifications_support_thread_idx
  on public.notifications(support_thread_id, recipient_id, created_at desc)
  where support_thread_id is not null;

-- Give active staff an in-app alert for each newly created pending order.
create or replace function public.notify_staff_new_order()
returns trigger
language plpgsql
security definer
set search_path = ''
set row_security = off
as $function$
begin
  if new.status = 'pending'::public.order_status and new.deleted_at is null then
    insert into public.notifications(
      recipient_id, order_id, notification_type, title, body
    )
    select m.user_id, new.id, 'admin_new_order',
           'Yangi buyurtma', 'Yangi yetkazib berish buyurtmasi yaratildi.'
    from public.admin_memberships m
    where m.is_active = true
      and m.staff_role in ('super_admin','admin','operator','supervisor')
    on conflict (recipient_id, order_id, notification_type) do nothing;
  end if;
  return new;
end;
$function$;

revoke all on function public.notify_staff_new_order() from public, anon, authenticated;
drop trigger if exists orders_notify_staff_new_order on public.orders;
create trigger orders_notify_staff_new_order
after insert on public.orders
for each row
when (new.status = 'pending'::public.order_status)
execute function public.notify_staff_new_order();


alter table public.support_threads enable row level security;
alter table public.support_messages enable row level security;

drop policy if exists support_threads_read_owner_or_staff on public.support_threads;
create policy support_threads_read_owner_or_staff
on public.support_threads for select to authenticated
using (
  user_id = (select auth.uid())
  or public.has_staff_role(array['super_admin','admin','operator','supervisor']::text[])
);

drop policy if exists support_messages_read_owner_or_staff on public.support_messages;
create policy support_messages_read_owner_or_staff
on public.support_messages for select to authenticated
using (
  exists (
    select 1 from public.support_threads t
    where t.id = support_messages.thread_id
      and (
        t.user_id = (select auth.uid())
        or public.has_staff_role(array['super_admin','admin','operator','supervisor']::text[])
      )
  )
);

revoke all on table public.support_threads, public.support_messages from public, anon, authenticated;
grant select on table public.support_threads, public.support_messages to authenticated;

-- Support notifications do not belong to an order. Keep order_id nullable and
-- link support messages to their conversation without exposing message content.
alter table public.notifications alter column order_id drop not null;
alter table public.notifications
  add column if not exists support_thread_id uuid
  references public.support_threads(id) on delete cascade;

create or replace function public.create_support_thread(
  p_subject text,
  p_message text
) returns uuid
language plpgsql
security definer
set search_path = ''
set row_security = off
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_thread_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_subject is null or char_length(btrim(p_subject)) not between 3 and 120 then
    raise exception 'Mavzu 3–120 belgi oralig‘ida bo‘lishi kerak.';
  end if;
  if p_message is null or char_length(btrim(p_message)) not between 1 and 2000 then
    raise exception 'Xabar 1–2000 belgi oralig‘ida bo‘lishi kerak.';
  end if;
  if (select count(*) from public.support_threads t
      where t.user_id = v_uid and t.status = 'open') >= 5 then
    raise exception 'Bir vaqtda 5 tadan ortiq ochiq murojaat bo‘lishi mumkin emas.';
  end if;
  if (select count(*) from public.support_threads t
      where t.user_id = v_uid
        and t.created_at > pg_catalog.now() - interval '24 hours') >= 10 then
    raise exception '24 soat ichida yangi murojaatlar limiti tugadi.';
  end if;

  insert into public.support_threads(user_id, subject)
  values (v_uid, btrim(p_subject))
  returning id into v_thread_id;

  insert into public.support_messages(thread_id, sender_id, body)
  values (v_thread_id, v_uid, btrim(p_message));

  insert into public.notifications(
    recipient_id, order_id, support_thread_id, notification_type, title, body
  )
  select m.user_id, null, v_thread_id, 'support_message',
         'Yangi murojaat', 'Yangi foydalanuvchi murojaati kelib tushdi.'
  from public.admin_memberships m
  where m.is_active = true
    and m.staff_role in ('super_admin','admin','operator','supervisor');

  return v_thread_id;
end;
$function$;

create or replace function public.send_support_message(
  p_thread_id uuid,
  p_message text
) returns uuid
language plpgsql
security definer
set search_path = ''
set row_security = off
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_owner uuid;
  v_status text;
  v_message_id uuid;
  v_is_staff boolean;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_message is null or char_length(btrim(p_message)) not between 1 and 2000 then
    raise exception 'Xabar 1–2000 belgi oralig‘ida bo‘lishi kerak.';
  end if;

  v_is_staff := public.has_staff_role(
    array['super_admin','admin','operator','supervisor']::text[]
  );
  select t.user_id, t.status into v_owner, v_status
  from public.support_threads t
  where t.id = p_thread_id
  for update;

  if not found then raise exception 'Murojaat topilmadi.'; end if;
  if v_owner <> v_uid and not v_is_staff then
    raise exception 'Bu murojaatga kirish huquqi yo‘q.';
  end if;
  if v_status <> 'open' then raise exception 'Yopilgan murojaatga yangi xabar yuborib bo‘lmaydi.'; end if;
  if (select count(*) from public.support_messages m
      where m.thread_id = p_thread_id
        and m.sender_id = v_uid
        and m.created_at > pg_catalog.now() - interval '1 minute') >= 10 then
    raise exception 'Bir daqiqada 10 tadan ortiq xabar yuborish mumkin emas.';
  end if;

  insert into public.support_messages(thread_id, sender_id, body)
  values (p_thread_id, v_uid, btrim(p_message))
  returning id into v_message_id;

  update public.support_threads
  set updated_at = pg_catalog.now()
  where id = p_thread_id;

  if v_uid = v_owner then
    insert into public.notifications(
      recipient_id, order_id, support_thread_id, notification_type, title, body
    )
    select m.user_id, null, p_thread_id, 'support_message',
           'Murojaatga yangi xabar', 'Foydalanuvchi murojaatga yangi xabar yozdi.'
    from public.admin_memberships m
    where m.is_active = true
      and m.staff_role in ('super_admin','admin','operator','supervisor');
  else
    insert into public.notifications(
      recipient_id, order_id, support_thread_id, notification_type, title, body
    )
    values (v_owner, null, p_thread_id, 'support_message',
            'Murojaatingizga javob', 'Nazar Express yordam xizmati javob yubordi.');
  end if;

  return v_message_id;
end;
$function$;

create or replace function public.mark_support_thread_read(p_thread_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
set row_security = off
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_owner uuid;
  v_count integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select user_id into v_owner
  from public.support_threads
  where id = p_thread_id;
  if not found then raise exception 'Murojaat topilmadi.'; end if;
  if v_owner <> v_uid and not public.has_staff_role(
    array['super_admin','admin','operator','supervisor']::text[]
  ) then
    raise exception 'Bu murojaatga kirish huquqi yo‘q.';
  end if;

  update public.support_messages
  set read_at = pg_catalog.now()
  where thread_id = p_thread_id
    and sender_id <> v_uid
    and read_at is null;
  get diagnostics v_count = row_count;
  update public.notifications
  set is_read = true
  where recipient_id = v_uid
    and support_thread_id = p_thread_id
    and is_read = false;
  return v_count;
end;
$function$;

create or replace function public.close_support_thread(p_thread_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
set row_security = off
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_owner uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select user_id into v_owner
  from public.support_threads
  where id = p_thread_id
  for update;
  if not found then raise exception 'Murojaat topilmadi.'; end if;
  if v_owner <> v_uid and not public.has_staff_role(
    array['super_admin','admin','operator','supervisor']::text[]
  ) then
    raise exception 'Bu murojaatni yopish huquqi yo‘q.';
  end if;
  update public.support_threads
  set status = 'closed', updated_at = pg_catalog.now()
  where id = p_thread_id and status = 'open';
  return found;
end;
$function$;

revoke all on function public.create_support_thread(text,text) from public, anon;
grant execute on function public.create_support_thread(text,text) to authenticated;
revoke all on function public.send_support_message(uuid,text) from public, anon;
grant execute on function public.send_support_message(uuid,text) to authenticated;
revoke all on function public.mark_support_thread_read(uuid) from public, anon;
grant execute on function public.mark_support_thread_read(uuid) to authenticated;
revoke all on function public.close_support_thread(uuid) from public, anon;
grant execute on function public.close_support_thread(uuid) to authenticated;

-- Realtime events are still constrained by the SELECT policies above.
do $function$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'support_messages'
  ) then
    alter publication supabase_realtime add table public.support_messages;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'support_threads'
  ) then
    alter publication supabase_realtime add table public.support_threads;
  end if;
end
$function$;
