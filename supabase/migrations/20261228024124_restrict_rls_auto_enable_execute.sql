-- Reconcile the recorded staging migration version without assuming the
-- helper exists in every fresh database. Never create or execute the helper.
DO $migration$
BEGIN
  IF pg_catalog.to_regprocedure('public.rls_auto_enable()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated';
  END IF;
END
$migration$;
