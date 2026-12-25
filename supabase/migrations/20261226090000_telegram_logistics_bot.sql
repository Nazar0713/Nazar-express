-- Telegram logistics bot: durable conversation state and service-role-only order actions.
alter table public.orders
  add column if not exists transport_mode text not null default 'car';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'orders_transport_mode_check'
      and conrelid = 'public.orders'::regclass
  ) then
    alter table public.orders
      add constraint orders_transport_mode_check
      check (transport_mode in ('car', 'scooter', 'foot'));
  end if;
end $$;

create table if not exists public.telegram_bot_sessions (
  telegram_chat_id bigint primary key check (telegram_chat_id > 0),
  user_id uuid not null references auth.users(id) on delete cascade,
  flow text not null check (flow in ('customer_order')),
  step text not null,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.telegram_bot_sessions enable row level security;
revoke all on public.telegram_bot_sessions from public, anon, authenticated;
grant all on public.telegram_bot_sessions to service_role;

create or replace function public.telegram_bot_create_order(
  p_chat_id bigint,
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_weight_grams integer,
  p_transport_mode text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid;
  v_order_id uuid;
  v_tracking_code text;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram akkaunti ilovaga ulanmagan'; end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid) then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;
  if exists (
    select 1 from public.profiles p
    where p.id = v_uid
      and p.role not in ('customer'::public.app_role, 'courier'::public.app_role)
  ) then
    raise exception 'Administrator akkaunti orqali buyurtma yaratib bo‘lmaydi';
  end if;
  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description, ''))) not between 2 and 500
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name, ''))) not between 2 and 100
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name, ''))) not between 2 and 100
     or pg_catalog.length(v_sender_digits) not between 9 and 15
     or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
    raise exception 'Buyurtma ma’lumotlarini tekshiring';
  end if;
  if p_weight_grams is null or p_weight_grams < 1 or p_weight_grams > 100000 then
    raise exception 'Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;
  if p_transport_mode is null or p_transport_mode not in ('car', 'scooter', 'foot') then
    raise exception 'Transport turi noto‘g‘ri';
  end if;

  insert into public.orders (
    customer_id, pickup_address, destination_address, parcel_description,
    weight_grams, transport_mode
  ) values (
    v_uid, pg_catalog.btrim(p_pickup_address), pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description), p_weight_grams, p_transport_mode
  ) returning id, tracking_code into v_order_id, v_tracking_code;

  insert into public.order_contacts (
    order_id, sender_name, sender_phone, recipient_name, recipient_phone
  ) values (
    v_order_id, pg_catalog.btrim(p_sender_name), pg_catalog.btrim(p_sender_phone),
    pg_catalog.btrim(p_recipient_name), pg_catalog.btrim(p_recipient_phone)
  );

  return pg_catalog.jsonb_build_object(
    'success', true, 'order_id', v_order_id, 'tracking_code', v_tracking_code
  );
end;
$function$;

create or replace function public.telegram_bot_accept_order(p_chat_id bigint, p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid;
  v_order public.orders%rowtype;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram akkaunti ilovaga ulanmagan'; end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = v_uid
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
      and p.is_available = true
  ) then raise exception 'Faqat tasdiqlangan va ishga chiqqan kuryer buyurtmani qabul qiladi'; end if;

  update public.orders
     set courier_id = v_uid, status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id
     and status = 'pending'::public.order_status
     and courier_id is null
  returning * into v_order;
  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma endi mavjud emas');
  end if;

  insert into public.order_events(order_id, actor_id, status, note)
  values (v_order.id, v_uid, 'assigned'::public.order_status, 'Telegram bot orqali kuryer qabul qildi');
  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (v_order.customer_id, v_order.id, 'order_status', 'Kuryer biriktirildi',
          'Buyurtmangizni kuryer qabul qildi.');
  return pg_catalog.jsonb_build_object('success', true, 'order_id', v_order.id, 'tracking_code', v_order.tracking_code);
end;
$function$;

revoke all on function public.telegram_bot_create_order(bigint,text,text,text,integer,text,text,text,text,text) from public, anon, authenticated;
grant execute on function public.telegram_bot_create_order(bigint,text,text,text,integer,text,text,text,text,text) to service_role;
revoke all on function public.telegram_bot_accept_order(bigint,uuid) from public, anon, authenticated;
grant execute on function public.telegram_bot_accept_order(bigint,uuid) to service_role;
