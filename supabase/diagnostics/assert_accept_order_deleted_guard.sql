-- Read-only regression assertions for the deleted-order acceptance guard.
-- Run only against a disposable/staging database after applying migrations.
DO $$
DECLARE
  v_function regprocedure := 'public.accept_order(uuid)'::regprocedure;
  v_definition text;
BEGIN
  SELECT pg_get_functiondef(v_function) INTO v_definition;

  IF NOT (SELECT prosecdef FROM pg_proc WHERE oid = v_function) THEN
    RAISE EXCEPTION 'accept_order must remain SECURITY DEFINER';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    WHERE p.oid = v_function
      AND p.proconfig @> ARRAY['search_path=""']
  ) THEN
    RAISE EXCEPTION 'accept_order must pin an empty search_path';
  END IF;

  IF position('deleted_at IS NULL' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'accept_order does not reject soft-deleted orders';
  END IF;

  IF has_function_privilege('anon', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous users can execute accept_order';
  END IF;

  IF NOT has_function_privilege('authenticated', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated users cannot execute accept_order';
  END IF;
END;
$$;
