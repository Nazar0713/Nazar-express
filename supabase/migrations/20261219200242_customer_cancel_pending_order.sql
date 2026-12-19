create or replace function public.customer_cancel_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.customer_id is distinct from auth.uid() then
    raise exception 'Only the customer who created the order can cancel it';
  end if;
  if v_order.status not in ('pending'::public.order_status, 'assigned'::public.order_status) then
    raise exception 'Order can only be cancelled before courier pickup';
  end if;
  update public.orders
     set status = 'cancelled'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;
  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, auth.uid(), 'cancelled'::public.order_status,
          'Buyurtma mijoz tomonidan bekor qilindi');
  if v_order.courier_id is not null then
    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (v_order.courier_id, p_order_id, 'order_status',
            'Buyurtma bekor qilindi',
            'Mijoz buyurtmani kuryer jo‘natmani olib ketishidan oldin bekor qildi.');
  end if;
  return pg_catalog.jsonb_build_object('success', true, 'status', 'cancelled');
end;
$function$;
revoke all on function public.customer_cancel_order(uuid) from public, anon;
grant execute on function public.customer_cancel_order(uuid) to authenticated;
