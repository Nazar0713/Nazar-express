-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261221102346
-- recorded name: restrict_direct_order_inserts
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

-- Force customer order creation through the validated SECURITY DEFINER RPC.
-- Direct table inserts could bypass the create_order input checks and receiver-code setup.
REVOKE INSERT ON TABLE public.orders FROM authenticated;
DROP POLICY IF EXISTS customer_create_own_pending_order ON public.orders;

-- Contact rows are created atomically by create_order; clients must not write them directly.
REVOKE INSERT ON TABLE public.order_contacts FROM authenticated;
DROP POLICY IF EXISTS customer_insert_contacts_for_own_pending_order ON public.order_contacts;
