-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261221112222
-- recorded name: super_admin_order_history_soft_delete
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.


alter table public.orders
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid references auth.users(id) on delete set null,
  add column if not exists deletion_reason text;

create index if not exists orders_not_deleted_created_idx
  on public.orders (created_at desc) where deleted_at is null;

drop policy if exists orders_read_customer_assigned_admin_or_open_feed on public.orders;
create policy orders_read_customer_assigned_admin_or_open_feed
on public.orders for select to authenticated
using (
  deleted_at is null and (
    customer_id = (select auth.uid())
    or courier_id = (select auth.uid())
    or (select public.is_admin())
    or (status = 'pending'::public.order_status and courier_id is null
        and (select public.is_active_courier()))
  )
);

drop policy if exists events_read_order_participants on public.order_events;
create policy events_read_order_participants
on public.order_events for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_events.order_id
      and o.deleted_at is null
      and (
        o.customer_id = (select auth.uid())
        or o.courier_id = (select auth.uid())
        or (select public.is_admin())
      )
  )
);

drop policy if exists contacts_read_customer_assigned_courier_admin on public.order_contacts;
create policy contacts_read_customer_assigned_courier_admin
on public.order_contacts for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_contacts.order_id
      and o.deleted_at is null
      and (
        o.customer_id = (select auth.uid())
        or o.courier_id = (select auth.uid())
        or (select public.is_admin())
      )
  )
);

create or replace function public.super_admin_delete_order(
  p_order_id uuid,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_reason text;
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'Buyurtma tarixini o‘chirish faqat Super Admin uchun ruxsat etilgan.';
  end if;

  if p_order_id is null then
    raise exception 'Buyurtma ID ko‘rsatilishi shart.';
  end if;

  v_reason := left(nullif(trim(coalesce(p_reason,'')),''),300);

  select * into v_order
  from public.orders
  where id = p_order_id and deleted_at is null
  for update;

  if not found then
    raise exception 'Buyurtma topilmadi yoki avval o‘chirilgan.';
  end if;

  update public.orders
  set deleted_at = pg_catalog.now(),
      deleted_by = (select auth.uid()),
      deletion_reason = v_reason,
      updated_at = pg_catalog.now()
  where id = p_order_id;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()),
    'order_history_soft_delete',
    v_order.customer_id,
    pg_catalog.jsonb_build_object(
      'order_id', v_order.id,
      'tracking_code', v_order.tracking_code,
      'previous_status', v_order.status,
      'reason', v_reason,
      'deleted_at', pg_catalog.now()
    )
  );

  return pg_catalog.jsonb_build_object('success', true, 'deleted', true);
end;
$function$;

revoke all on function public.super_admin_delete_order(uuid,text) from public, anon;
grant execute on function public.super_admin_delete_order(uuid,text) to authenticated;

