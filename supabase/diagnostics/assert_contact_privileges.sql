-- Static permission assertions for the contact privacy boundary.
-- Run after all security migrations on an isolated Supabase development branch.
-- Runtime positive/negative JWT role tests are documented in
-- supabase/diagnostics/security-regression-test-plan.md.

do $test$
declare
  v_function regprocedure := 'public.admin_get_order_contact_details(uuid)'::regprocedure;
  v_config text[];
  v_definition text;
begin
  if has_table_privilege('authenticated', 'public.order_contacts', 'select') then
    raise exception 'FAIL: authenticated clients still have table-level SELECT on order_contacts';
  end if;

  if has_column_privilege('authenticated', 'public.order_contacts', 'sender_phone', 'select')
     or has_column_privilege('authenticated', 'public.order_contacts', 'recipient_phone', 'select') then
    raise exception 'FAIL: authenticated clients still have direct phone-column access';
  end if;

  if not has_column_privilege('authenticated', 'public.order_contacts', 'sender_name', 'select')
     or not has_column_privilege('authenticated', 'public.order_contacts', 'recipient_name', 'select') then
    raise exception 'FAIL: participant name-column access was unintentionally removed';
  end if;

  if has_function_privilege('anon', v_function, 'execute') then
    raise exception 'FAIL: anon can execute the staff contact RPC';
  end if;

  if not has_function_privilege('authenticated', v_function, 'execute') then
    raise exception 'FAIL: authenticated staff cannot invoke the staff contact RPC';
  end if;

  select p.proconfig, pg_catalog.pg_get_functiondef(p.oid)
    into v_config, v_definition
    from pg_catalog.pg_proc p
   where p.oid = v_function;

  if not coalesce(v_config @> array['search_path=""'], false) then
    raise exception 'FAIL: staff contact RPC must pin an empty search_path';
  end if;

  if position('SECURITY DEFINER' in upper(v_definition)) = 0
     or position('has_staff_role' in v_definition) = 0
     or position('super_admin' in v_definition) = 0
     or position('admin' in v_definition) = 0
     or position('operator' in v_definition) = 0
     or position('supervisor' in v_definition) = 0 then
    raise exception 'FAIL: staff contact RPC is missing its expected privilege boundary';
  end if;

  raise notice 'PASS: phone columns are hidden from direct authenticated reads; staff RPC is constrained.';
end;
$test$;
