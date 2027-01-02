-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261225144233
-- recorded name: support_legacy_app_no_code_delivery_completion
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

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
  v_effective_status public.order_status := p_next_status;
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
    'completed'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;

  -- Backward compatibility: older app builds request awaiting_confirmation
  -- as the "delivered" action. In temporary no-code mode, complete directly.
  if p_next_status = 'awaiting_confirmation'::public.order_status then
    v_effective_status := 'completed'::public.order_status;
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then raise exception 'Order not found'; end if;
  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can update this order';
  end if;

  if not (
    (v_order.status = 'assigned'::public.order_status and v_effective_status = 'picked_up'::public.order_status)
    or (v_order.status = 'picked_up'::public.order_status and v_effective_status = 'in_transit'::public.order_status)
    or (v_order.status = 'in_transit'::public.order_status and v_effective_status = 'completed'::public.order_status)
    or (v_order.status = 'awaiting_confirmation'::public.order_status and v_effective_status = 'completed'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  if v_effective_status = 'completed'::public.order_status then
    v_note := 'Buyurtma kuryer tomonidan tasdiqlash kodisiz yakunlandi (vaqtinchalik tartib).';
    v_notification := 'Buyurtmangiz kuryer tomonidan yetkazilgan deb belgilandi.';
  elsif v_effective_status = 'picked_up'::public.order_status then
    v_note := 'Kuryer jo‘natmani olib ketdi';
    v_notification := 'Kuryer jo‘natmangizni olib ketdi.';
  else
    v_note := 'Jo‘natma manzilga qarab yo‘lda';
    v_notification := 'Jo‘natmangiz manzilga qarab yo‘lda.';
  end if;

  update public.orders
     set status = v_effective_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), v_effective_status, v_note);

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    case when v_effective_status = 'completed'::public.order_status
      then 'Buyurtma yetkazildi' else 'Buyurtma holati yangilandi' end,
    v_notification
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', v_effective_status);
end;
$function$;
