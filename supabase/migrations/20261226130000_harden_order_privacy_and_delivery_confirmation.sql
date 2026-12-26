-- Security hardening for order contact privacy, courier visibility and optional
-- four-digit delivery confirmation. This migration is for the test branch only.

begin;

-- Customer preference applies to newly created orders. Existing orders that
-- already have a confirmation-code record retain the requirement.
alter table public.profiles
  add column if not exists delivery_code_enabled boolean not null default false;

alter table public.orders
  add column if not exists delivery_code_required boolean not null default false;

update public.orders o
   set delivery_code_required = true
 where exists (
   select 1
     from public.delivery_codes dc
    where dc.order_id = o.id
 )
   and o.status in (
     'pending'::public.order_status,
     'assigned'::public.order_status,
     'picked_up'::public.order_status,
     'in_transit'::public.order_status,
     'awaiting_confirmation'::public.order_status
   );

-- A courier must be approved and available before the open-order RLS policy
-- allows the courier to read the order feed.
create or replace function public.is_active_courier()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = 'off'
as $function$
  select public.is_approved_available_courier();
$function$;

revoke all on function public.is_active_courier() from public, anon;
grant execute on function public.is_active_courier() to authenticated;

-- Authenticated customers may read participant names, but never phone columns.
-- Admin/service access can be added later through a separately authorized RPC.
revoke all privileges on table public.order_contacts from anon, authenticated;
grant select (order_id, sender_name, recipient_name)
  on table public.order_contacts to authenticated;

-- Customers control this preference for orders created after the change.
create or replace function public.set_delivery_code_preference(p_enabled boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;
  if p_enabled is null then
    raise exception 'Preference value is required';
  end if;

  update public.profiles
     set delivery_code_enabled = p_enabled,
         updated_at = pg_catalog.now()
   where id = (select auth.uid())
     and role = 'customer'::public.app_role;

  if not found then
    raise exception 'Customer profile not found';
  end if;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'delivery_code_enabled', p_enabled
  );
end;
$function$;

revoke all on function public.set_delivery_code_preference(boolean) from public, anon;
grant execute on function public.set_delivery_code_preference(boolean) to authenticated;

-- New orders snapshot the customer's preference. Codes are no longer created
-- or disclosed at order creation; they are issued at the delivery handover.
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
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
  v_code_required boolean := false;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if not exists (select 1 from public.profiles p where p.id = v_uid) then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;

  if not exists (
    select 1 from public.profiles p
     where p.id = v_uid and p.role = 'customer'::public.app_role
  ) then
    raise exception 'Buyurtma faqat mijoz akkaunti orqali yaratilishi mumkin';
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

  select coalesce(p.delivery_code_enabled, false)
    into v_code_required
    from public.profiles p
   where p.id = v_uid;

  insert into public.orders (
    customer_id, pickup_address, destination_address,
    parcel_description, weight_grams, delivery_code_required
  )
  values (
    v_uid,
    pg_catalog.btrim(p_pickup_address),
    pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description),
    p_weight_grams,
    v_code_required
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
    'tracking_code', v_tracking_code
  );
end;
$function$;

revoke all on function public.create_order(text,text,text,text,text,text,text,integer) from public, anon;
grant execute on function public.create_order(text,text,text,text,text,text,text,integer) to authenticated;

-- Courier progress may reach in_transit, but cannot mark a delivery completed.
-- The handover RPC below is the only route from in_transit to completion.
create or replace function public.advance_delivery_status(
  p_order_id uuid,
  p_next_status public.order_status
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_note text;
  v_notification text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1
      from public.profiles p
     where p.id = (select auth.uid())
       and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
       and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer buyurtma holatini yangilashi mumkin.';
  end if;

  if p_next_status is null or p_next_status not in (
    'picked_up'::public.order_status,
    'in_transit'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;

  select *
    into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then
    raise exception 'Order not found';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can update this order';
  end if;

  if not (
    (v_order.status = 'assigned'::public.order_status and p_next_status = 'picked_up'::public.order_status)
    or (v_order.status = 'picked_up'::public.order_status and p_next_status = 'in_transit'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  if p_next_status = 'picked_up'::public.order_status then
    v_note := 'Kuryer jo‘natmani olib ketdi';
    v_notification := 'Kuryer jo‘natmangizni olib ketdi.';
  else
    v_note := 'Jo‘natma manzilga qarab yo‘lda';
    v_notification := 'Jo‘natmangiz manzilga qarab yo‘lda.';
  end if;

  update public.orders
     set status = p_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), p_next_status, v_note);

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    'Buyurtma holati yangilandi', v_notification
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', p_next_status);
end;
$function$;

revoke all on function public.advance_delivery_status(uuid, public.order_status) from public, anon;
grant execute on function public.advance_delivery_status(uuid, public.order_status) to authenticated;

-- At handover, either issue a one-time four-digit code to the customer or,
-- when the customer disabled the preference for this order, complete directly.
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

  select *
    into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then
    raise exception 'Buyurtma topilmadi.';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Faqat biriktirilgan kuryer bu amalni bajarishi mumkin.';
  end if;

  if not exists (
    select 1
      from public.profiles p
     where p.id = (select auth.uid())
       and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
       and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Kuryer tasdiqlangan bo‘lishi kerak.';
  end if;

  if v_order.status <> 'in_transit'::public.order_status then
    raise exception 'Tasdiqlash faqat buyurtma yo‘lda bo‘lganda so‘raladi.';
  end if;

  delete from public.delivery_codes
   where order_id = p_order_id;

  if v_order.delivery_code_required then
    v_bytes := extensions.gen_random_bytes(4);
    v_number :=
        (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
      + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
      + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
      + pg_catalog.get_byte(v_bytes, 3)::bigint;
    v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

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
      p_order_id, (select auth.uid()),
      'awaiting_confirmation'::public.order_status,
      '4 xonali yetkazib berish tasdiqlash kodi mijozga yuborildi'
    );

    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (
      v_order.customer_id, p_order_id, 'delivery_confirmation',
      'Yetkazib berishni tasdiqlash kodi',
      'Kuryer buyurtmani topshirmoqda. 4 xonali tasdiqlash kodi: ' || v_code ||
      '. Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.'
    );

    return pg_catalog.jsonb_build_object(
      'success', true,
      'status', 'awaiting_confirmation',
      'code_required', true
    );
  end if;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id, (select auth.uid()),
    'completed'::public.order_status,
    'Buyurtma mijoz sozlamasiga ko‘ra tasdiqlash kodisiz yakunlandi'
  );

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    'Buyurtma yetkazildi',
    'Jo‘natmangiz kuryer tomonidan yetkazildi.'
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'status', 'completed',
    'code_required', false
  );
end;
$function$;

revoke all on function public.request_delivery_confirmation(uuid) from public, anon;
grant execute on function public.request_delivery_confirmation(uuid) to authenticated;

-- New orders use four digits; eight-character legacy hashes remain verifiable
-- for already-created orders during the transition.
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
    select 1
      from public.profiles p
     where p.id = (select auth.uid())
       and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
       and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer tasdiqlash kodini kiritishi mumkin.';
  end if;

  v_normalized := upper(pg_catalog.btrim(coalesce(p_code, '')));
  if v_normalized !~ '^([0-9]{4}|[0-9A-F]{8})$' then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  end if;

  select *
    into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can confirm delivery';
  end if;

  if v_order.status <> 'awaiting_confirmation'::public.order_status then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  end if;

  select *
    into v_code
    from public.delivery_codes
   where order_id = p_order_id
   for update;

  if not found or v_code.consumed_at is not null
     or v_code.expires_at <= pg_catalog.now() or v_code.attempts >= 5 then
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
    p_order_id, (select auth.uid()),
    'completed'::public.order_status,
    'Yetkazib berish qabul qiluvchi kodi bilan tasdiqlandi'
  );

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    'Buyurtma yetkazildi',
    'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma yakunlandi.'
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', 'completed');
end;
$function$;

revoke all on function public.confirm_delivery_code(uuid,text) from public, anon;
grant execute on function public.confirm_delivery_code(uuid,text) to authenticated;

commit;
