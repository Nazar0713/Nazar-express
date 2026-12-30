-- Force customer order creation through the validated SECURITY DEFINER RPC.
-- Direct table inserts could bypass the create_order input checks and receiver-code setup.
REVOKE INSERT ON TABLE public.orders FROM authenticated;
DROP POLICY IF EXISTS customer_create_own_pending_order ON public.orders;

-- Contact rows are created atomically by create_order; clients must not write them directly.
REVOKE INSERT ON TABLE public.order_contacts FROM authenticated;
DROP POLICY IF EXISTS customer_insert_contacts_for_own_pending_order ON public.order_contacts;
