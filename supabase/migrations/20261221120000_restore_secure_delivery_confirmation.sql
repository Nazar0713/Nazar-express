-- Restore secure receiver-code confirmation for completed deliveries.
-- The delivery code is returned once to the customer at order creation; only its hash is stored.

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
  v_order_id uuid;
  v_tracking_code text;
  v_delivery_code text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if length(trim(coalesce(p_pickup_address, ''))) < 5
     or length(trim(coalesce(p_destination_address, ''))) < 5
     or length(trim(coalesce(p_parcel_description, ''))) < 2
     or length(trim(coalesce(p_sender_name, ''))) < 2
     or length(trim(coalesce(p_sender_phone, ''))) < 5
     or length(trim(coalesce(p_recipient_name, ''))) < 2
     or length(trim(coalesce(p_recipient_phone, ''))) < 5 then
    raise exception 'Please complete all required order fields';
  end if;

  if p_weight_grams is not null and (p_weight_grams < 1 or p_weight_grams > 100000) then
    raise exception 'Invalid parcel weight';
  end if;

  insert into public.orders (
    customer_id, pickup_address, destination_address,
    parcel_description, weight_grams
  )
  values (
    (select auth.uid()), trim(p_pickup_address), trim(p_destination_address),
    trim(p_parcel_description), p_weight_grams
  )
  returning id, tracking_code into v_order_id, v_tracking_code;

  insert into public.order_contacts (
    order_id, sender_name, sender_phone, recipient_name, recipient_phone
  )
  values (
    v_order_id, trim(p_sender_name), trim(p_sender_phone),
    trim(p_recipient_name), trim(p_recipient_phone)
  );

  v_delivery_code := upper(substr(encode(extensions.gen_random_bytes(5), 'hex'), 1, 8));

  insert into public.delivery_codes (
    order_id, code_hash, expires_at, attempts, consumed_at
  )
  values (
    v_order_id,
    encode(extensions.digest(v_delivery_code, 'sha256'), 'hex'),
    pg_catalog.now() + interval '48 hours',
    0,
    null
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'tracking_code', v_tracking_code,
    'delivery_code', v_delivery_code
  );
end;
$function$;

revoke all on function public.create_order(text,text,text,text,text,text,text,integer) from public, anon;
grant execute on function public.create_order(text,text,text,text,text,text,text,integer) to authenticated;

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
    raise exception 'Faqat tasdiqlangan kuryer buyurtma holatini yangilashi mumkin.';
  end if;

  if p_next_status is null or p_next_status not in (
    'picked_up'::public.order_status,
    'in_transit'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;

  select * into v_order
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
    or (v_order.status = 'in_transit'::public.order_status and p_next_status = 'awaiting_confirmation'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  update public.orders
     set status = p_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id, (select auth.uid()), p_next_status,
    case p_next_status
      when 'picked_up'::public.order_status then 'Kuryer jo‘natmani olib ketdi'
      when 'in_transit'::public.order_status then 'Jo‘natma manzilga qarab yo‘lda'
      else 'Jo‘natma qabul qiluvchiga topshirildi, tasdiqlash kodi kutilmoqda'
    end
  );

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    'Buyurtma holati yangilandi',
    case p_next_status
      when 'picked_up'::public.order_status then 'Kuryer jo‘natmangizni olib ketdi.'
      when 'in_transit'::public.order_status then 'Jo‘natmangiz manzilga qarab yo‘lda.'
      else 'Jo‘natma qabul qiluvchiga topshirildi. Yetkazish kodi bilan tasdiqlanadi.'
    end
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', p_next_status);
end;
$function$;

revoke all on function public.advance_delivery_status(uuid, public.order_status) from public, anon;
grant execute on function public.advance_delivery_status(uuid, public.order_status) to authenticated;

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

  v_normalized := upper(trim(coalesce(p_code, '')));
  if v_normalized !~ '^[0-9A-F]{8}$' then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Kod noto‘g‘ri');
  end if;

  select * into v_order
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

  select * into v_code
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
  values (p_order_id, (select auth.uid()), 'completed'::public.order_status, 'Yetkazib berish qabul qiluvchi kodi bilan tasdiqlandi');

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
