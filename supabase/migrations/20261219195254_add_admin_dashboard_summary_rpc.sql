create or replace function public.admin_dashboard_summary()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_summary jsonb;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin','operator','supervisor']::text[]) then
    raise exception 'Administrator access required';
  end if;
  select pg_catalog.jsonb_build_object(
    'total_couriers', (select count(*) from public.profiles p where p.role='courier'::public.app_role or p.courier_enabled=true),
    'available_couriers', (select count(*) from public.profiles p where (p.role='courier'::public.app_role or p.courier_enabled=true) and p.is_available=true),
    'pending_couriers', (select count(*) from public.profiles p where (p.role='courier'::public.app_role or p.courier_enabled=true) and p.courier_review='pending'::public.courier_review_status),
    'total_orders', (select count(*) from public.orders),
    'new_orders', (select count(*) from public.orders o where o.status='pending'::public.order_status),
    'active_orders', (select count(*) from public.orders o where o.status not in ('completed'::public.order_status,'cancelled'::public.order_status,'failed'::public.order_status)),
    'completed_orders', (select count(*) from public.orders o where o.status='completed'::public.order_status)
  ) into v_summary;
  return v_summary;
end;
$$;
revoke all on function public.admin_dashboard_summary() from public, anon;
grant execute on function public.admin_dashboard_summary() to authenticated;
