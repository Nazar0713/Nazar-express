-- Runs only against the disposable local Supabase database in CI.
-- All fixture writes are rolled back at the end of this file.
\set ON_ERROR_STOP on
BEGIN;

DO $$
DECLARE
  v_table text;
  v_column text;
  v_def text;
BEGIN
  FOREACH v_table IN ARRAY ARRAY['profiles', 'orders', 'order_contacts'] LOOP
    IF to_regclass('public.' || v_table) IS NULL THEN
      RAISE EXCEPTION 'Required table public.% is missing', v_table;
    END IF;
    IF NOT EXISTS (
      SELECT 1
      FROM pg_catalog.pg_class c
      WHERE c.oid = to_regclass('public.' || v_table)
        AND c.relrowsecurity
    ) THEN
      RAISE EXCEPTION 'RLS is not enabled on public.%', v_table;
    END IF;
  END LOOP;

  IF has_table_privilege('anon', 'public.order_contacts', 'SELECT') THEN
    RAISE EXCEPTION 'anon must not read order_contacts directly';
  END IF;
  IF has_table_privilege('authenticated', 'public.order_contacts', 'SELECT') THEN
    RAISE EXCEPTION 'authenticated must not read order_contacts directly';
  END IF;

  FOREACH v_column IN ARRAY ARRAY['sender_phone', 'recipient_phone'] LOOP
    IF has_column_privilege('anon', 'public.order_contacts', v_column, 'SELECT') THEN
      RAISE EXCEPTION 'anon has direct SELECT on order_contacts.%', v_column;
    END IF;
    IF has_column_privilege('authenticated', 'public.order_contacts', v_column, 'SELECT') THEN
      RAISE EXCEPTION 'authenticated has direct SELECT on order_contacts.%', v_column;
    END IF;
  END LOOP;

  IF to_regprocedure('public.get_order_contacts(uuid[])') IS NULL THEN
    RAISE EXCEPTION 'Scoped contact RPC is missing';
  END IF;
  IF has_function_privilege('anon', 'public.get_order_contacts(uuid[])', 'EXECUTE') THEN
    RAISE EXCEPTION 'anon must not execute get_order_contacts';
  END IF;
  IF NOT has_function_privilege('authenticated', 'public.get_order_contacts(uuid[])', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated must be able to execute scoped contact RPC';
  END IF;

  v_def := pg_catalog.pg_get_functiondef(
    'public.get_order_contacts(uuid[])'::regprocedure
  );
  IF position('v_can_view_phones' IN v_def) = 0
     OR position('super_admin' IN v_def) = 0
     OR position('admin' IN v_def) = 0 THEN
    RAISE EXCEPTION 'Scoped contact RPC does not contain the expected staff phone guard';
  END IF;
END
$$;

-- Test the application staff-role helper with separate authenticated identities.
INSERT INTO auth.users (
  instance_id, id, aud, role, email, encrypted_password,
  email_confirmed_at, created_at, updated_at,
  raw_app_meta_data, raw_user_meta_data
) VALUES
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000101', 'authenticated', 'authenticated', 'ci-customer@nazar.invalid', '', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000102', 'authenticated', 'authenticated', 'ci-courier@nazar.invalid', '', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000103', 'authenticated', 'authenticated', 'ci-operator@nazar.invalid', '', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
  ('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000104', 'authenticated', 'authenticated', 'ci-supervisor@nazar.invalid', '', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000105', 'authenticated', 'authenticated', 'ci-admin@nazar.invalid', '', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000106', 'authenticated', 'authenticated', 'ci-superadmin@nazar.invalid', '', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.admin_memberships (user_id, staff_role, is_active)
VALUES
  ('00000000-0000-0000-0000-000000000103', 'operator', true),
  ('00000000-0000-0000-0000-000000000104', 'supervisor', true),
  ('00000000-0000-0000-0000-000000000105', 'admin', true),
  ('00000000-0000-0000-0000-000000000106', 'super_admin', true)
ON CONFLICT (user_id) DO UPDATE
SET staff_role = EXCLUDED.staff_role, is_active = EXCLUDED.is_active;

SET LOCAL ROLE authenticated;

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
DO $$ BEGIN
  IF public.has_staff_role(ARRAY['super_admin','admin','operator','supervisor']) THEN
    RAISE EXCEPTION 'customer unexpectedly has staff privileges';
  END IF;
END $$;

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000102', true);
DO $$ BEGIN
  IF public.has_staff_role(ARRAY['super_admin','admin','operator','supervisor']) THEN
    RAISE EXCEPTION 'courier unexpectedly has staff privileges';
  END IF;
END $$;

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000103', true);
DO $$ BEGIN
  IF NOT public.has_staff_role(ARRAY['super_admin','admin','operator','supervisor']) THEN
    RAISE EXCEPTION 'operator staff role was not recognized';
  END IF;
  IF public.has_staff_role(ARRAY['super_admin','admin']) THEN
    RAISE EXCEPTION 'operator unexpectedly has admin phone privilege';
  END IF;
END $$;

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000104', true);
DO $$ BEGIN
  IF NOT public.has_staff_role(ARRAY['super_admin','admin','operator','supervisor']) THEN
    RAISE EXCEPTION 'supervisor staff role was not recognized';
  END IF;
  IF public.has_staff_role(ARRAY['super_admin','admin']) THEN
    RAISE EXCEPTION 'supervisor unexpectedly has admin phone privilege';
  END IF;
END $$;

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000105', true);
DO $$ BEGIN
  IF NOT public.has_staff_role(ARRAY['admin','super_admin']) THEN
    RAISE EXCEPTION 'admin staff role was not recognized';
  END IF;
  IF public.has_staff_role(ARRAY['super_admin']) THEN
    RAISE EXCEPTION 'admin unexpectedly has super-admin privilege';
  END IF;
END $$;

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000106', true);
DO $$ BEGIN
  IF NOT public.has_staff_role(ARRAY['super_admin']) THEN
    RAISE EXCEPTION 'super_admin staff role was not recognized';
  END IF;
END $$;

RESET ROLE;
ROLLBACK;
