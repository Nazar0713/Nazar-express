-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261221114824
-- recorded name: super_admin_restore_deleted_orders
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.


create or replace function public.super_admin_list_deleted_orders()
returns setof jsonb
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'O‘chirilgan buyurtmalarni faqat Super Admin ko‘ra oladi.';
  end if;
  return query
    select pg_catalog.jsonb_build_object(
      'id', o.id,
      'tracking_code', o.tracking_code,
      'status', o.status,
      'deleted_at', o.deleted_at,
      'deletion_reason', o.deletion_reason,
      'created_at', o.created_at
    )
    from public.orders o
    where o.deleted_at is not null
    order by o.deleted_at desc
    limit 500;
end;
$function$;

create or replace function public.super_admin_restore_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'Buyurtmani tiklash faqat Super Admin uchun ruxsat etilgan.';
  end if;
  select * into v_order from public.orders
  where id = p_order_id and deleted_at is not null
  for update;
  if not found then
    raise exception 'O‘chirilgan buyurtma topilmadi.';
  end if;
  update public.orders
  set deleted_at = null, deleted_by = null, deletion_reason = null,
      updated_at = pg_catalog.now()
  where id = p_order_id;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()), 'order_history_restore', v_order.customer_id,
    pg_catalog.jsonb_build_object(
      'order_id', v_order.id,
      'tracking_code', v_order.tracking_code,
      'restored_at', pg_catalog.now()
    )
  );
  return pg_catalog.jsonb_build_object('success', true, 'restored', true);
end;
$function$;

revoke all on function public.super_admin_list_deleted_orders() from public, anon;
revoke all on function public.super_admin_restore_order(uuid) from public, anon;
grant execute on function public.super_admin_list_deleted_orders() to authenticated;
grant execute on function public.super_admin_restore_order(uuid) to authenticated;

