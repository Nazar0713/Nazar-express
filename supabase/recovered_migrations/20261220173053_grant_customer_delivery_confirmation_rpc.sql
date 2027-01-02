-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220173053
-- recorded name: grant_customer_delivery_confirmation_rpc
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

REVOKE ALL ON FUNCTION public.confirm_delivery_code(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid,text) TO authenticated;
