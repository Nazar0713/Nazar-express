-- Restrict direct API execution of the SECURITY DEFINER event-trigger function.
-- PostgreSQL event triggers invoke their function through the event-trigger mechanism;
-- application roles do not need EXECUTE permission on this function.
REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;
