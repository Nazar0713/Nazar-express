-- Static database assertions for the delivery-confirmation security boundary.
-- Run only after the security migrations on an isolated Supabase test database.
-- This does not replace JWT-based integration tests in the regression plan.

do $test$
declare
  v_advance text;
  v_request text;
  v_confirm text;
  v_create text;
  v_preference text;
  v_staff_contact text;
begin
  if has_table_privilege('authenticated', 'public.order_contacts', 'select')
     or has_column_privilege('authenticated', 'public.order_contacts', 'sender_phone', 'select')
     or has_column_privilege('authenticated', 'public.order_contacts', 'recipient_phone', 'select') then
    raise exception 'FAIL: authenticated still has direct order contact phone access';
  end if;

  if not has_column_privilege('authenticated', 'public.order_contacts', 'sender_name', 'select')
     or not has_column_privilege('authenticated', 'public.order_contacts', 'recipient_name', 'select') then
    raise exception 'FAIL: authenticated participant name access is missing';
  end if;

  if has_function_privilege('anon', 'public.request_delivery_confirmation(uuid)', 'execute')
     or has_function_privilege('anon', 'public.confirm_delivery_code(uuid,text)', 'execute')
     or has_function_privilege('anon', 'public.advance_delivery_status(uuid,public.order_status)', 'execute') then
    raise exception 'FAIL: anon can execute a delivery workflow RPC';
  end if;

  if not has_function_privilege('authenticated', 'public.request_delivery_confirmation(uuid)', 'execute')
     or not has_function_privilege('authenticated', 'public.confirm_delivery_code(uuid,text)', 'execute')
     or not has_function_privilege('authenticated', 'public.advance_delivery_status(uuid,public.order_status)', 'execute') then
    raise exception 'FAIL: authenticated delivery workflow RPC grant is missing';
  end if;

  select pg_catalog.pg_get_functiondef('public.advance_delivery_status(uuid,public.order_status)'::regprocedure)
    into v_advance;
  select pg_catalog.pg_get_functiondef('public.request_delivery_confirmation(uuid)'::regprocedure)
    into v_request;
  select pg_catalog.pg_get_functiondef('public.confirm_delivery_code(uuid,text)'::regprocedure)
    into v_confirm;
  select pg_catalog.pg_get_functiondef('public.create_order(text,text,text,text,text,text,text,integer)'::regprocedure)
    into v_create;
  select pg_catalog.pg_get_functiondef('public.set_delivery_code_preference(boolean)'::regprocedure)
    into v_preference;
  select pg_catalog.pg_get_functiondef('public.admin_get_order_contact_details(uuid)'::regprocedure)
    into v_staff_contact;

  if position('is_eligible_assigned_courier' in v_advance) = 0
     or position('picked_up' in v_advance) = 0
     or position('in_transit' in v_advance) = 0
     or position('completed' in v_advance) > 0 then
    raise exception 'FAIL: courier progress RPC can bypass the handover confirmation flow';
  end if;

  if position('delivery_code_required' in v_request) = 0
     or position('awaiting_confirmation' in v_request) = 0
     or position('completed' in v_request) = 0
     or position('is_eligible_assigned_courier' in v_request) = 0 then
    raise exception 'FAIL: handover RPC does not enforce the order preference and courier eligibility';
  end if;

  if position('attempts >= 5' in v_confirm) = 0
     or position('consumed_at' in v_confirm) = 0
     or position('expires_at' in v_confirm) = 0
     or position('is_eligible_assigned_courier' in v_confirm) = 0 then
    raise exception 'FAIL: confirmation RPC is missing expiry, attempt, consumption, or courier checks';
  end if;

  if position('role = ''customer''::public.app_role' in v_create) = 0 then
    raise exception 'FAIL: create_order is not restricted to customer profiles';
  end if;

  if position('role = ''customer''::public.app_role' in v_preference) = 0 then
    raise exception 'FAIL: delivery-code preference is not restricted to customer profiles';
  end if;

  if position('has_staff_role' in v_staff_contact) = 0
     or position('operator' in v_staff_contact) = 0
     or position('supervisor' in v_staff_contact) = 0
     or position('admin' in v_staff_contact) = 0
     or position('super_admin' in v_staff_contact) = 0 then
    raise exception 'FAIL: staff contact RPC role gate is incomplete';
  end if;

  if to_regprocedure('public.is_eligible_assigned_courier()') is null then
    raise exception 'FAIL: assigned-courier eligibility helper is missing';
  end if;

  if position('is_available' in pg_catalog.pg_get_functiondef(
       'public.is_eligible_assigned_courier()'::regprocedure
     )) > 0 then
    raise exception 'FAIL: assigned-courier helper must not depend on availability';
  end if;

  if has_function_privilege('anon', 'public.is_eligible_assigned_courier()', 'execute')
     or not has_function_privilege('authenticated', 'public.is_eligible_assigned_courier()', 'execute') then
    raise exception 'FAIL: assigned-courier helper EXECUTE grants are incorrect';
  end if;

  if not exists (
    select 1
      from pg_catalog.pg_proc p
      join pg_catalog.pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname = 'is_eligible_assigned_courier'
       and p.prosecdef = true
       and coalesce(array_to_string(p.proconfig, ','), '') like '%search_path=%'
       and coalesce(array_to_string(p.proconfig, ','), '') like '%search_path=""%'
       and coalesce(array_to_string(p.proconfig, ','), '') like '%row_security=off%'
  ) then
    raise exception 'FAIL: assigned-courier helper must be SECURITY DEFINER with empty search_path and row_security off';
  end if;

  if position('is_approved_available_courier' in pg_catalog.pg_get_functiondef(
       'public.is_active_courier()'::regprocedure
     )) = 0 then
    raise exception 'FAIL: open-feed eligibility must continue to require availability';
  end if;

  raise notice 'PASS: static delivery, assigned-courier eligibility, customer-role, and contact-privacy assertions.';
end;
$test$;
