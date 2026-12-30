DO $$
DECLARE
  v_function regprocedure := 'public.handle_new_user()'::regprocedure;
BEGIN
  IF has_function_privilege('authenticated', v_function, 'EXECUTE')
     OR has_function_privilege('anon', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Clients can execute the auth profile trigger function directly';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    WHERE p.oid = v_function
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=""']
  ) THEN
    RAISE EXCEPTION 'Auth profile trigger function must pin its SECURITY DEFINER search_path';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_trigger AS t
    WHERE t.tgrelid = 'auth.users'::regclass
      AND t.tgname = 'on_auth_user_phone_confirmed'
      AND t.tgenabled = 'O'
      AND t.tgfoid = v_function
  ) THEN
    RAISE EXCEPTION 'Verified phone profile synchronization trigger is missing or disabled';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'profiles'
      AND column_name = 'phone'
  ) THEN
    RAISE EXCEPTION 'profiles.phone column is missing';
  END IF;
END;
$$;
