-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220055115
-- recorded name: temporarily_disable_delivery_confirmation_codes
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

-- Temporarily disable all receiver/courier delivery confirmation codes.
-- Delivery is completed by the assigned courier through the normal status transition.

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
begin
  if auth.uid() is null then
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
    auth.uid(), trim(p_pickup_address), trim(p_destination_address),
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

  return jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'tracking_code', v_tracking_code
  );
end;
$function$;

revoke all on function public.create_order(text,text,text,text,text,text,text,integer) from public;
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
  if auth.uid() is null then
    raise exception 'Authentication required';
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

  if v_order.courier_id is distinct from auth.uid() then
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

  update public.orders
     set status = p_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id, auth.uid(), p_next_status,
    case p_next_status
      when 'completed'::public.order_status then 'Buyurtma kuryer tomonidan mijozga topshirildi'
      else 'Buyurtma holati kuryer tomonidan yangilandi'
    end
  );

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    case p_next_status
      when 'completed'::public.order_status then 'Buyurtma yetkazildi'
      else 'Buyurtma holati yangilandi'
    end,
    case p_next_status
      when 'picked_up'::public.order_status then 'Kuryer jo‘natmangizni olib ketdi.'
      when 'in_transit'::public.order_status then 'Jo‘natmangiz manzilga qarab yo‘lda.'
      when 'completed'::public.order_status then 'Jo‘natmangiz mijozga topshirildi va buyurtma yakunlandi.'
      else 'Buyurtma holati yangilandi.'
    end
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', p_next_status);
end;
$function$;

revoke all on function public.advance_delivery_status(uuid, public.order_status) from public, anon;
grant execute on function public.advance_delivery_status(uuid, public.order_status) to authenticated;

-- Disable the old code-based completion endpoint for every client role.
revoke all on function public.confirm_delivery_code(uuid, text) from public, anon, authenticated;

