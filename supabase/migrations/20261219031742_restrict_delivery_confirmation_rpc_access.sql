-- Restrict receiver confirmation RPC to authenticated users only.
REVOKE EXECUTE ON FUNCTION public.confirm_delivery_code(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid, text) TO authenticated;
