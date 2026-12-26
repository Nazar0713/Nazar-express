-- Static/regression assertions for migration 20261226180000.
-- Run only after applying that migration to an isolated test database.
-- Runtime authorization tests must additionally execute as real JWT roles.

do $$
declare
  v_order_fn text;
  v_staff_fn text;
  v_membership_column boolean;
begin
  select pg_catalog.pg_get_functiondef('public.admin_manage_order(uuid,text,uuid,text)'::regprocedure)
    into v_order_fn;
  if position('courier_review' in v_order_fn) = 0
     or position('approved' in v_order_fn) = 0
     or position('is_available' in v_order_fn) = 0 then
    raise exception 'Courier assignment eligibility check is incomplete.';
  end if;

  select pg_catalog.pg_get_functiondef('public.super_admin_manage_staff(uuid,text,boolean)'::regprocedure)
    into v_staff_fn;
  if position('profile_role_before_staff' in v_staff_fn) = 0 then
    raise exception 'Staff role preservation logic is missing.';
  end if;

  select exists (
    select 1
      from information_schema.columns
     where table_schema='public'
       and table_name='admin_memberships'
       and column_name='profile_role_before_staff'
  ) into v_membership_column;
  if not v_membership_column then
    raise exception 'admin_memberships.profile_role_before_staff column is missing.';
  end if;
end;
$$;

-- Required runtime matrix (must be executed with actual user JWTs):
-- 1. assigned courier: approved + available => assignment succeeds.
-- 2. rejected courier => assignment denied.
-- 3. pending courier => assignment denied.
-- 4. approved but unavailable courier => assignment denied.
-- 5. customer/staff without order-management role => assignment denied.
-- 6. operator => assign allowed; cancel/fail denied.
-- 7. admin/super_admin => assign/cancel/fail allowed within order state rules.
-- 8. staff activation: preserve original customer/courier profile role in
--    profile_role_before_staff, set active staff profile role to admin.
-- 9. staff deactivation: restore the captured original profile role.
-- 10. legacy staff membership with unknown prior role: do not guess or
--     overwrite profile.role; flag for manual reconciliation.
