-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261225144202
-- recorded name: temporarily_disable_courier_confirmation_codes
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

-- Temporarily disable courier delivery confirmation codes.
-- Couriers may mark their assigned in-transit (or legacy awaiting-confirmation) orders completed.
-- Keep authentication, approved-courier checks, ownership checks, event history and notifications.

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
    'completed'::public.order_status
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
    or (v_order.status = 'in_transit'::public.order_status and p_next_status = 'completed'::public.order_status)
    or (v_order.status = 'awaiting_confirmation'::public.order_status and p_next_status = 'completed'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  if p_next_status = 'completed'::public.order_status then
    v_note := 'Buyurtma kuryer tomonidan tasdiqlash kodisiz yakunlandi (vaqtinchalik tartib).';
    v_notification := 'Buyurtmangiz kuryer tomonidan yetkazilgan deb belgilandi.';
  elsif p_next_status = 'picked_up'::public.order_status then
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
    case when p_next_status = 'completed'::public.order_status
      then 'Buyurtma yetkazildi' else 'Buyurtma holati yangilandi' end,
    v_notification
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', p_next_status);
end;
$function$;

-- Stop issuing and accepting codes while this temporary mode is active.
revoke all on function public.request_delivery_confirmation(uuid) from public, anon, authenticated;
revoke all on function public.confirm_delivery_code(uuid,text) from public, anon, authenticated;

-- New orders no longer generate or return a receiver confirmation code.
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
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid) then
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
  insert into public.orders (customer_id, pickup_address, destination_address, parcel_description, weight_grams)
  values (v_uid, pg_catalog.btrim(p_pickup_address), pg_catalog.btrim(p_destination_address),
          pg_catalog.btrim(p_parcel_description), p_weight_grams)
  returning id, tracking_code into v_order_id, v_tracking_code;
  insert into public.order_contacts (order_id, sender_name, sender_phone, recipient_name, recipient_phone)
  values (v_order_id, pg_catalog.btrim(p_sender_name), pg_catalog.btrim(p_sender_phone),
          pg_catalog.btrim(p_recipient_name), pg_catalog.btrim(p_recipient_phone));
  return pg_catalog.jsonb_build_object(
    'success', true, 'order_id', v_order_id, 'tracking_code', v_tracking_code
  );
end;
$function$;

revoke all on function public.create_order(text,text,text,text,text,text,text,integer) from public, anon;
grant execute on function public.create_order(text,text,text,text,text,text,text,integer) to authenticated;

