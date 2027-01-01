-- Disposable local Supabase only. Run after the schema and PR #58/#59 migrations.
-- All fixture records use fixed UUIDs and are rolled back at the end.
BEGIN;

DO $$
DECLARE
  v_super uuid := '10000000-0000-0000-0000-000000000001';
  v_admin uuid := '10000000-0000-0000-0000-000000000002';
  v_operator uuid := '10000000-0000-0000-0000-000000000003';
  v_supervisor uuid := '10000000-0000-0000-0000-000000000004';
  v_customer uuid := '10000000-0000-0000-0000-000000000005';
  v_courier uuid := '10000000-0000-0000-0000-000000000006';
  v_unrelated uuid := '10000000-0000-0000-0000-000000000007';
  v_order uuid := '20000000-0000-0000-0000-000000000001';
  v_rows integer;
  v_phone text;
  v_failed boolean;
BEGIN
  INSERT INTO auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at)
  VALUES
    (v_super, 'authenticated', 'authenticated', 'role-super@nazar.test', '', now(), now(), now()),
    (v_admin, 'authenticated', 'authenticated', 'role-admin@nazar.test', '', now(), now(), now()),
    (v_operator, 'authenticated', 'authenticated', 'role-operator@nazar.test', '', now(), now(), now()),
    (v_supervisor, 'authenticated', 'authenticated', 'role-supervisor@nazar.test', '', now(), now(), now()),
    (v_customer, 'authenticated', 'authenticated', 'role-customer@nazar.test', '', now(), now(), now()),
    (v_courier, 'authenticated', 'authenticated', 'role-courier@nazar.test', '', now(), now(), now()),
    (v_unrelated, 'authenticated', 'authenticated', 'role-unrelated@nazar.test', '', now(), now(), now());

  INSERT INTO public.profiles(id, role, full_name, phone)
  VALUES
    (v_super, 'admin', 'Test Super Admin', '+998900000001'),
    (v_admin, 'admin', 'Test Admin', '+998900000002'),
    (v_operator, 'admin', 'Test Operator', '+998900000003'),
    (v_supervisor, 'admin', 'Test Supervisor', '+998900000004'),
    (v_customer, 'customer', 'Test Customer', '+998900000005'),
    (v_courier, 'courier', 'Test Courier', '+998900000006'),
    (v_unrelated, 'customer', 'Test Unrelated', '+998900000007');

  INSERT INTO public.admin_memberships(user_id, staff_role, is_active, created_by)
  VALUES
    (v_super, 'super_admin', true, v_super),
    (v_admin, 'admin', true, v_super),
    (v_operator, 'operator', true, v_super),
    (v_supervisor, 'supervisor', true, v_super);

  INSERT INTO public.orders(
    id, customer_id, courier_id, pickup_address, destination_address, parcel_description, status
  ) VALUES (
    v_order, v_customer, v_courier, 'Test pickup', 'Test destination', 'Test parcel', 'assigned'
  );
  INSERT INTO public.order_contacts(order_id, sender_name, sender_phone, recipient_name, recipient_phone)
  VALUES (v_order, 'Sender Test', '+998901111111', 'Recipient Test', '+998902222222');

  -- Super Admin always sees phones.
  PERFORM set_config('request.jwt.claim.sub', v_super::text, true);
  SELECT count(*) INTO v_rows FROM public.get_order_contacts(ARRAY[v_order]);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_rows <> 1 OR v_phone <> '+998901111111' THEN
    RAISE EXCEPTION 'Super Admin should see contact phones';
  END IF;

  -- Unallowed admin/operator/supervisor see names but no phone numbers.
  PERFORM set_config('request.jwt.claim.sub', v_admin::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone IS NOT NULL THEN RAISE EXCEPTION 'Unallowed admin saw phone'; END IF;

  PERFORM set_config('request.jwt.claim.sub', v_operator::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone IS NOT NULL THEN RAISE EXCEPTION 'Unallowed operator saw phone'; END IF;

  PERFORM set_config('request.jwt.claim.sub', v_supervisor::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone IS NOT NULL THEN RAISE EXCEPTION 'Unallowed supervisor saw phone'; END IF;

  -- Super Admin grants admin and operator access.
  PERFORM set_config('request.jwt.claim.sub', v_super::text, true);
  PERFORM public.super_admin_set_contact_phone_access(v_admin, true);
  PERFORM public.super_admin_set_contact_phone_access(v_operator, true);

  PERFORM set_config('request.jwt.claim.sub', v_admin::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone <> '+998901111111' THEN RAISE EXCEPTION 'Allowed admin did not see phone'; END IF;

  PERFORM set_config('request.jwt.claim.sub', v_operator::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone <> '+998901111111' THEN RAISE EXCEPTION 'Allowed operator did not see phone'; END IF;

  -- Customer and assigned courier see own order names only.
  PERFORM set_config('request.jwt.claim.sub', v_customer::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone IS NOT NULL THEN RAISE EXCEPTION 'Customer saw phone'; END IF;

  PERFORM set_config('request.jwt.claim.sub', v_courier::text, true);
  SELECT sender_phone INTO v_phone FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_phone IS NOT NULL THEN RAISE EXCEPTION 'Courier saw phone'; END IF;

  -- Unrelated user receives no rows.
  PERFORM set_config('request.jwt.claim.sub', v_unrelated::text, true);
  SELECT count(*) INTO v_rows FROM public.get_order_contacts(ARRAY[v_order]);
  IF v_rows <> 0 THEN RAISE EXCEPTION 'Unrelated user received order contacts'; END IF;

  -- Non-Super-Admin cannot grant access.
  v_failed := false;
  BEGIN
    PERFORM public.super_admin_set_contact_phone_access(v_supervisor, true);
  EXCEPTION WHEN OTHERS THEN
    v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'Non-Super-Admin was able to grant access'; END IF;

  -- Deactivation trigger revokes existing allowlist access.
  PERFORM set_config('request.jwt.claim.sub', v_super::text, true);
  UPDATE public.admin_memberships SET is_active = false WHERE user_id = v_operator;
  IF EXISTS (SELECT 1 FROM public.admin_contact_phone_access WHERE user_id = v_operator) THEN
    RAISE EXCEPTION 'Deactivation did not revoke phone access';
  END IF;

  -- Audit records exist for successful grant/revoke operations.
  IF (SELECT count(*) FROM public.admin_audit_logs
      WHERE actor_id = v_super
        AND action IN ('contact_phone_access_granted', 'contact_phone_access_revoked')) < 2 THEN
    RAISE EXCEPTION 'Missing contact phone access audit records';
  END IF;

  -- Service role must retain backend access for trusted integrations.
  IF NOT has_table_privilege('service_role', 'public.order_contacts', 'SELECT') THEN
    RAISE EXCEPTION 'service_role lost direct order_contacts SELECT';
  END IF;
  PERFORM set_config('role', 'service_role', true);
  SELECT count(*) INTO v_rows FROM public.order_contacts WHERE order_id = v_order;
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'service_role could not read order_contacts';
  END IF;
  PERFORM set_config('role', 'postgres', true);
  PERFORM set_config('request.jwt.claim.sub', v_super::text, true);

  -- Public/anon cannot execute privileged control RPCs; authenticated can execute.
  IF has_function_privilege('anon', 'public.super_admin_set_contact_phone_access(uuid,boolean)', 'EXECUTE') THEN
    RAISE EXCEPTION 'anon unexpectedly has grant RPC execute';
  END IF;
  IF NOT has_function_privilege('authenticated', 'public.super_admin_set_contact_phone_access(uuid,boolean)', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated lacks grant RPC execute';
  END IF;
END;
$$;

ROLLBACK;
