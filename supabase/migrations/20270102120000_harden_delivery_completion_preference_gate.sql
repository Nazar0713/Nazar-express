-- Prevent courier status RPC from bypassing the customer's delivery-code preference.
-- Completion must use confirm_delivery_code() when the order snapshot requires a code,
-- or complete_delivery_without_code() when the customer opted out.
-- This migration is forward-only. Do not apply to Production without separate release approval.

do $preflight$
begin
  if not exists (
    select 1
      from information_schema.columns
     where table_schema = 'public'
       and table_name = 'orders'
       and column_name = 'requires_delivery_code'
  ) then
    raise exception 'Missing orders.requires_delivery_code. Apply customer_delivery_code_preference migration first.';
  end if;

  if to_regprocedure('public.complete_delivery_without_code(uuid)') is null then
    raise exception 'Missing public.complete_delivery_without_code(uuid). Apply customer_delivery_code_preference migration first.';
  end if;
end;
$preflight$;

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

  -- completed is intentionally excluded. It is reachable only through the
  -- preference-aware code-confirmation or no-code completion RPC.
  if p_next_status is null or p_next_status not in (
    'picked_up'::public.order_status,
    'in_transit'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;

  select *
    into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Order not found';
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
    or
    (v_order.status = 'in_transit'::public.order_status
      and p_next_status = 'awaiting_confirmation'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  if p_next_status = 'picked_up'::public.order_status then
    v_note := 'Kuryer jo‘natmani olib ketdi';
    v_notification := 'Kuryer jo‘natmangizni olib ketdi.';
  elsif p_next_status = 'in_transit'::public.order_status then
    v_note := 'Jo‘natma manzilga qarab yo‘lda';
    v_notification := 'Jo‘natmangiz manzilga qarab yo‘lda.';
  else
    v_note := 'Jo‘natma topshirish bosqichida; yakunlash uchun buyurtma sozlamasiga mos tasdiq talab qilinadi';
    v_notification := 'Jo‘natma topshirish bosqichida. Yetkazish tasdig‘i kutilmoqda.';
  end if;

  update public.orders
     set status = p_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), p_next_status, v_note);

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    'Buyurtma holati yangilandi',
    v_notification
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'status', p_next_status,
    'requires_delivery_code', v_order.requires_delivery_code
  );
end;
$function$;

revoke all on function public.advance_delivery_status(uuid, public.order_status)
  from public, anon;
grant execute on function public.advance_delivery_status(uuid, public.order_status)
  to authenticated;
