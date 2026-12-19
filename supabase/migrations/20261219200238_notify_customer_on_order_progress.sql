create or replace function public.accept_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order_id uuid;
  v_courier_id uuid;
  v_customer_id uuid;
  v_status public.order_status;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if not public.is_active_courier() then
    raise exception 'Courier is not active and available';
  end if;
  update public.orders
     set courier_id = auth.uid(),
         status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id
     and status = 'pending'::public.order_status
     and courier_id is null
  returning id, courier_id, customer_id, status
       into v_order_id, v_courier_id, v_customer_id, v_status;
  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Order is no longer available');
  end if;
  insert into public.order_events(order_id, actor_id, status, note)
  values (v_order_id, auth.uid(), v_status, 'Buyurtma kuryer tomonidan qabul qilindi');
  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (v_customer_id, v_order_id, 'order_status', 'Kuryer biriktirildi',
    'Buyurtmangizni kuryer qabul qildi va yetkazishga tayyorlanmoqda.');
  return pg_catalog.jsonb_build_object('success', true, 'order_id', v_order_id,
    'courier_id', v_courier_id, 'status', v_status);
end;
$function$;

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
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.courier_id is distinct from auth.uid() then
    raise exception 'Only the assigned courier can update this order';
  end if;
  if not (
    (v_order.status = 'assigned'::public.order_status and p_next_status = 'picked_up'::public.order_status)
    or (v_order.status = 'picked_up'::public.order_status and p_next_status = 'in_transit'::public.order_status)
    or (v_order.status = 'in_transit'::public.order_status and p_next_status = 'awaiting_confirmation'::public.order_status)
  ) then raise exception 'This status transition is not allowed'; end if;
  update public.orders set status = p_next_status, updated_at = pg_catalog.now()
   where id = p_order_id;
  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, auth.uid(), p_next_status, 'Buyurtma holati kuryer tomonidan yangilandi');
  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
    case p_next_status
      when 'picked_up'::public.order_status then 'Kuryer jo‘natmangizni olib ketdi.'
      when 'in_transit'::public.order_status then 'Jo‘natmangiz manzilga qarab yo‘lda.'
      when 'awaiting_confirmation'::public.order_status then 'Jo‘natma yetkazildi. Qabul qiluvchi tasdiqlash kodi bilan yakunlashi kerak.'
      else 'Buyurtma holati yangilandi.'
    end
  );
  return pg_catalog.jsonb_build_object('success', true, 'status', p_next_status);
end;
$function$;

revoke all on function public.accept_order(uuid) from public, anon;
grant execute on function public.accept_order(uuid) to authenticated;
revoke all on function public.advance_delivery_status(uuid, public.order_status) from public, anon;
grant execute on function public.advance_delivery_status(uuid, public.order_status) to authenticated;
