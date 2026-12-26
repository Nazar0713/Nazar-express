-- Restore the 4-digit delivery confirmation RPCs explicitly in this migration.
-- These definitions make the checked-in migration chain self-contained and ensure
-- authenticated Flutter clients can execute both RPCs.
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

  -- A fresh code may be requested while the order is in transit, or
  -- after an earlier code has expired while the order awaits confirmation.
  -- The active-code check below prevents resetting the five-attempt limit.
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

  -- Do not let repeated requests reset the five-attempt guessing limit.
  -- An active code (including one whose attempts are exhausted) remains valid
  -- or locked until expiry; only then may a fresh code be issued.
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

-- Prevent couriers from completing an order by calling advance_delivery_status directly.
-- Delivery completion is only allowed through confirm_delivery_code after a valid recipient code.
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
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer buyurtma holatini yangilashi mumkin.';
  end if;

  -- This RPC may only record pickup and transit. It must never complete an order
  -- or move it into awaiting_confirmation; request_delivery_confirmation owns that step.
  if p_next_status is null or p_next_status not in (
    'picked_up'::public.order_status,
    'in_transit'::public.order_status
  ) then
    raise exception 'Yetkazib berishni yakunlash uchun qabul qiluvchining tasdiqlash kodi kerak.';
  end if;

  select *
    into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Faol buyurtma topilmadi.';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can update this order';
  end if;

  if not (
    (v_order.status = 'assigned'::public.order_status
      and p_next_status = 'picked_up'::public.order_status)
    or
    (v_order.status = 'picked_up'::public.order_status
      and p_next_status = 'in_transit'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  update public.orders
     set status = p_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    p_next_status,
    case p_next_status
      when 'picked_up'::public.order_status then 'Kuryer jo‘natmani olib ketdi'
      else 'Jo‘natma manzilga qarab yo‘lda'
    end
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    'Buyurtma holati yangilandi',
    case p_next_status
      when 'picked_up'::public.order_status then 'Kuryer jo‘natmangizni olib ketdi.'
      else 'Jo‘natmangiz manzilga qarab yo‘lda.'
    end
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'status', p_next_status
  );
end;
$function$;

revoke all on function public.advance_delivery_status(uuid, public.order_status)
  from public, anon;
grant execute on function public.advance_delivery_status(uuid, public.order_status)
  to authenticated;
