-- Historical guard migration: reject NULL or unsupported administrator order actions.
-- The guard is preserved in the admin_manage_order definition from the preceding migration and strengthened by later role-specific migrations.
DO $$
BEGIN
  IF position('p_action is null' in pg_get_functiondef('public.admin_manage_order(uuid,text,uuid,text)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'admin_manage_order NULL-action guard is missing';
  END IF;
END;
$$;
