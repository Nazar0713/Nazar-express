create or replace function public.admin_manage_order(
  p_order_id uuid,
  p_action text,
  p_courier_id uuid default null,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_previous_courier uuid;
  v_next_status public.order_status;
  v_note text;
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Administrator access required';
  end if;

  if p_action is null or p_action not in ('assign', 'cancel', 'fail') then
    raise exception 'Invalid administrator order action';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;

  v_previous_courier := v_order.courier_id;
  v_note := left(coalesce(nullif(trim(p_note), ''), 'Administrator action'), 300);

  if p_action = 'assign' then
    if p_courier_id is null then raise exception 'Courier is required'; end if;
    if v_order.status not in ('pending'::public.order_status, 'assigned'::public.order_status) then
      raise exception 'Courier can only be assigned before pickup';
    end if;
    if not exists (
      select 1 from public.profiles p
      where p.id = p_courier_id
        and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
    ) then raise exception 'Courier profile not found'; end if;

    update public.orders
       set courier_id = p_courier_id, status = 'assigned'::public.order_status,
           updated_at = pg_catalog.now()
     where id = p_order_id;

    insert into public.order_events(order_id, actor_id, status, note)
    values (p_order_id, auth.uid(), 'assigned'::public.order_status, v_note);

    if v_previous_courier is distinct from p_courier_id then
      insert into public.notifications(recipient_id, order_id, notification_type, title, body)
      values (p_courier_id, p_order_id, 'order_assigned',
              'Buyurtma biriktirildi', 'Administrator Sizga buyurtma biriktirdi.');
      if v_previous_courier is not null then
        insert into public.notifications(recipient_id, order_id, notification_type, title, body)
        values (v_previous_courier, p_order_id, 'order_reassigned',
                'Buyurtma boshqa kuryerga berildi', 'Buyurtma boshqa kuryerga biriktirildi.');
      end if;
    end if;
    return pg_catalog.jsonb_build_object('success', true, 'status', 'assigned', 'courier_id', p_courier_id);
  end if;

  if v_order.status in ('completed'::public.order_status, 'cancelled'::public.order_status, 'failed'::public.order_status) then
    raise exception 'Terminal order cannot be changed';
  end if;

  if p_action = 'cancel' then
    v_next_status := 'cancelled'::public.order_status;
  else
    v_next_status := 'failed'::public.order_status;
  end if;

  update public.orders set status = v_next_status, updated_at = pg_catalog.now()
  where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, auth.uid(), v_next_status, v_note);

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
    case when p_action = 'cancel' then 'Buyurtma administrator tomonidan bekor qilindi.'
         else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end
  );

  if v_previous_courier is not null then
    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (
      v_previous_courier, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
      case when p_action = 'cancel' then 'Buyurtma administrator tomonidan bekor qilindi.'
           else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end
    );
  end if;
  return pg_catalog.jsonb_build_object('success', true, 'status', v_next_status);
end;
$function$;

revoke all on function public.admin_manage_order(uuid, text, uuid, text) from public, anon;
grant execute on function public.admin_manage_order(uuid, text, uuid, text) to authenticated;
