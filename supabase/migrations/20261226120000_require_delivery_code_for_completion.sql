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
