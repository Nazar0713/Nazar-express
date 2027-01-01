-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations.statements[1]
-- Version: 20270101103252
-- Name: only_approved_couriers_see_open_orders
-- Recovery archive only. Do not apply blindly.

create or replace function public.is_active_courier()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
      and p.is_available = true
  );
$$;