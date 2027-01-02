-- Customer-controlled delivery confirmation preference.
-- New profiles default to OFF. Each order snapshots the preference at creation.
-- Existing open orders with legacy receiver codes retain the requirement, but
-- their obsolete 8-character codes are cleared so a fresh 4-digit code can be issued.

alter table public.profiles
  add column if not exists requires_delivery_code boolean not null default false;

alter table public.orders
  add column if not exists requires_delivery_code boolean not null default false;

update public.orders o
   set requires_delivery_code = true
 where o.status not in (
       'completed'::public.order_status,
       'cancelled'::public.order_status,
       'failed'::public.order_status
   )
   and exists (
     select 1 from public.delivery_codes dc where dc.order_id = o.id
   );

-- Legacy orders already waiting for the old 8-character code must return
-- to in_transit so the courier can request a new 4-digit code after this migration.
update public.orders o
   set status = 'in_transit'::public.order_status,
       updated_at = pg_catalog.now()
 where o.status = 'awaiting_confirmation'::public.order_status
   and exists (
     select 1 from public.delivery_codes dc where dc.order_id = o.id
   );

delete from public.delivery_codes dc
 using public.orders o
 where o.id = dc.order_id
   and o.status not in (
     'completed'::public.order_status,
     'cancelled'::public.order_status,
     'failed'::public.order_status
   )
   and dc.consumed_at is null;

create or replace function public.set_delivery_code_preference(p_enabled boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if p_enabled is null then
    raise exception 'Preference value is required';
  end if;
  -- Staff accounts must not use the customer-only preference RPC.
  if public.has_staff_role(
    array['super_admin','admin','operator','supervisor']::text[]
  ) then
    raise exception 'Staff accounts cannot change customer preferences';
  end if;

  update public.profiles
     set requires_delivery_code = p_enabled,
         updated_at = pg_catalog.now()
   where id = v_uid;
  if not found then
    raise exception 'Profile not found';
  end if;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'requires_delivery_code', p_enabled
  );
end;
$function$;

revoke all on function public.set_delivery_code_preference(boolean) from public, anon;
grant execute on function public.set_delivery_code_preference(boolean) to authenticated;

-- The server, not the mobile client, reads and snapshots the customer's preference.
create or replace function public.create_order(
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text,
  p_weight_grams integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_order_id uuid;
  v_tracking_code text;
  v_requires_delivery_code boolean := false;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select coalesce(p.requires_delivery_code, false)
    into v_requires_delivery_code
    from public.profiles p
   where p.id = v_uid;
  if not found then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;

  if public.is_admin() then
    raise exception 'Administrator akkaunti orqali mijoz buyurtmasi yaratib bo‘lmaydi';
  end if;

  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description, ''))) not between 2 and 500
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name, ''))) not between 2 and 100
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name, ''))) not between 2 and 100
     or pg_catalog.length(v_sender_digits) not between 9 and 15
     or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
    raise exception 'Buyurtma ma’lumotlarini tekshiring: manzil, ism va telefon raqamlari to‘liq bo‘lishi kerak';
  end if;

  if p_weight_grams is not null and (p_weight_grams < 1 or p_weight_grams > 100000) then
    raise exception 'Jo‘natma og‘irligi 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;

  insert into public.orders (
    customer_id, pickup_address, destination_address,
    parcel_description, weight_grams, requires_delivery_code
  )
  values (
    v_uid,
    pg_catalog.btrim(p_pickup_address),
    pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description),
    p_weight_grams,
    v_requires_delivery_code
  )
  returning id, tracking_code into v_order_id, v_tracking_code;

  insert into public.order_contacts (
    order_id, sender_name, sender_phone, recipient_name, recipient_phone
  )
  values (
    v_order_id,
    pg_catalog.btrim(p_sender_name),
    pg_catalog.btrim(p_sender_phone),
    pg_catalog.btrim(p_recipient_name),
    pg_catalog.btrim(p_recipient_phone)
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'tracking_code', v_tracking_code,
    'requires_delivery_code', v_requires_delivery_code
  );
end;
$function$;

revoke all on function public.create_order(text,text,text,text,text,text,text,integer) from public, anon;
grant execute on function public.create_order(text,text,text,text,text,text,text,integer) to authenticated;

create or replace function public.request_delivery_confirmation(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_code text;
  v_bytes bytea;
  v_number bigint;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Buyurtma topilmadi.';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Faqat biriktirilgan kuryer bu amalni bajarishi mumkin.';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Kuryer tasdiqlangan bo‘lishi kerak.';
  end if;

  if v_order.requires_delivery_code is not true then
    raise exception 'Bu buyurtmada mijoz tasdiqlash kodini o‘chirgan.';
  end if;

  if v_order.status not in (
    'in_transit'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Tasdiqlash kodi faqat buyurtma yo‘lda yoki muddati tugagan kodni yangilash bosqichida so‘raladi.';
  end if;

  v_bytes := extensions.gen_random_bytes(4);
  v_number :=
      (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes, 3)::bigint;
  v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

  if exists (
    select 1
      from public.delivery_codes dc
     where dc.order_id = p_order_id
       and dc.consumed_at is null
       and dc.expires_at > pg_catalog.now()
  ) then
    raise exception 'Tasdiqlash kodi hali amal qiladi yoki urinishlar limiti tugagan. Keyinroq qayta urinib ko‘ring.';
  end if;

  delete from public.delivery_codes where order_id = p_order_id;
  insert into public.delivery_codes(order_id, code_hash, expires_at, attempts, consumed_at)
  values (
    p_order_id,
    encode(extensions.digest(v_code, 'sha256'), 'hex'),
    pg_catalog.now() + interval '24 hours',
    0,
    null
  );

  update public.orders
     set status = 'awaiting_confirmation'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'awaiting_confirmation'::public.order_status,
    '4 xonali yetkazib berish tasdiqlash kodi yuborildi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'delivery_confirmation',
    'Yetkazib berishni tasdiqlash kodi',
    'Kuryer buyurtmani topshirmoqda. 4 xonali tasdiqlash kodi: '
      || v_code
      || '. Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.'
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'status', 'awaiting_confirmation'
  );
end;
$function$;

revoke all on function public.request_delivery_confirmation(uuid) from public, anon;
grant execute on function public.request_delivery_confirmation(uuid) to authenticated;

create or replace function public.confirm_delivery_code(
  p_order_id uuid,
  p_code text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_code public.delivery_codes%rowtype;
  v_normalized text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer tasdiqlash kodini kiritishi mumkin.';
  end if;

  v_normalized := pg_catalog.btrim(coalesce(p_code, ''));
  if v_normalized !~ '^[0-9]{4}$' then
    return pg_catalog.jsonb_build_object('success', false, 'message', '4 xonali kod noto‘g‘ri');
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can confirm delivery';
  end if;

  if v_order.requires_delivery_code is not true then
    raise exception 'Bu buyurtmada tasdiqlash kodi talab qilinmaydi.';
  end if;

  if v_order.status <> 'awaiting_confirmation'::public.order_status then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  end if;

  select * into v_code
    from public.delivery_codes
   where order_id = p_order_id
   for update;

  if not found
     or v_code.consumed_at is not null
     or v_code.expires_at <= pg_catalog.now()
     or v_code.attempts >= 5 then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
  end if;

  update public.delivery_codes
     set attempts = attempts + 1
   where order_id = p_order_id;

  if v_code.code_hash <> encode(extensions.digest(v_normalized, 'sha256'), 'hex') then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  end if;

  update public.delivery_codes
     set consumed_at = pg_catalog.now()
   where order_id = p_order_id;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'completed'::public.order_status,
    'Yetkazib berish qabul qiluvchi kodi bilan tasdiqlandi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    'Buyurtma yetkazildi',
    'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma yakunlandi.'
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', 'completed');
end;
$function$;

revoke all on function public.confirm_delivery_code(uuid, text) from public, anon;
grant execute on function public.confirm_delivery_code(uuid, text) to authenticated;

-- Orders for which the customer opted out can be completed only by the
-- assigned, approved courier and only from the in-transit state.
create or replace function public.complete_delivery_without_code(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer buyurtmani yakunlashi mumkin.';
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Faol buyurtma topilmadi.';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Faqat biriktirilgan kuryer buyurtmani yakunlashi mumkin.';
  end if;

  if v_order.requires_delivery_code is true then
    raise exception 'Bu buyurtma uchun qabul qiluvchining 4 xonali kodi shart.';
  end if;

  if v_order.status <> 'in_transit'::public.order_status then
    raise exception 'Buyurtma faqat yo‘lda holatidan yakunlanishi mumkin.';
  end if;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'completed'::public.order_status,
    'Yetkazib berish mijoz tanlovi bo‘yicha kodsiz yakunlandi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    'Buyurtma yetkazildi',
    'Kuryer buyurtmani yetkazilgan deb belgiladi.'
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', 'completed');
end;
$function$;

revoke all on function public.complete_delivery_without_code(uuid) from public, anon;
grant execute on function public.complete_delivery_without_code(uuid) to authenticated;
