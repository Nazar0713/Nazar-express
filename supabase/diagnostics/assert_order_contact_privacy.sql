DO $$
DECLARE
  v_function regprocedure := 'public.get_order_contacts(uuid[])'::regprocedure;
BEGIN
  IF has_table_privilege('authenticated', 'public.order_contacts', 'SELECT')
     OR has_column_privilege(
       'authenticated', 'public.order_contacts', 'sender_phone', 'SELECT'
     )
     OR has_column_privilege(
       'authenticated', 'public.order_contacts', 'recipient_phone', 'SELECT'
     ) THEN
    RAISE EXCEPTION 'Authenticated users can still directly read order contacts';
  END IF;

  IF has_table_privilege('anon', 'public.order_contacts', 'SELECT')
     OR has_column_privilege(
       'anon', 'public.order_contacts', 'sender_phone', 'SELECT'
     )
     OR has_column_privilege(
       'anon', 'public.order_contacts', 'recipient_phone', 'SELECT'
     ) THEN
    RAISE EXCEPTION 'Anonymous users can still directly read order contacts';
  END IF;

  IF has_function_privilege('anon', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous users can execute get_order_contacts';
  END IF;

  IF NOT has_function_privilege('authenticated', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated users cannot execute get_order_contacts';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    WHERE p.oid = v_function
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=""']
  ) THEN
    RAISE EXCEPTION 'get_order_contacts must be SECURITY DEFINER with a pinned search_path';
  END IF;
END;
$$;
