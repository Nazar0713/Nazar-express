-- Staging-only copy of PR #58 migration. Kept outside supabase/migrations
-- so the Production migration chain is not changed.
-- Keep participant phone numbers server-side.
-- Customers and assigned couriers receive contact names only.
-- Active staff can retrieve names for active orders; only admins can retrieve phones.
CREATE OR REPLACE FUNCTION public.get_order_contacts(p_order_ids uuid[])
RETURNS TABLE (
  order_id uuid,
  sender_name text,
  sender_phone text,
  recipient_name text,
  recipient_phone text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_can_view_all_contacts boolean;
  v_can_view_phones boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF COALESCE(pg_catalog.cardinality(p_order_ids), 0) > 100 THEN
    RAISE EXCEPTION 'At most 100 order IDs may be requested';
  END IF;
  v_can_view_all_contacts := public.has_staff_role(
    ARRAY['super_admin','admin','operator','supervisor']::text[]
  );
  v_can_view_phones := public.has_staff_role(
    ARRAY['super_admin','admin']::text[]
  );
  RETURN QUERY
  SELECT oc.order_id, oc.sender_name,
    CASE WHEN v_can_view_phones THEN oc.sender_phone ELSE NULL::text END,
    oc.recipient_name,
    CASE WHEN v_can_view_phones THEN oc.recipient_phone ELSE NULL::text END
  FROM public.order_contacts AS oc
  JOIN public.orders AS o ON o.id = oc.order_id
  WHERE oc.order_id = ANY(COALESCE(p_order_ids, ARRAY[]::uuid[]))
    AND o.deleted_at IS NULL
    AND (o.customer_id = v_uid OR o.courier_id = v_uid OR v_can_view_all_contacts);
END;
$function$;
REVOKE ALL ON FUNCTION public.get_order_contacts(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_order_contacts(uuid[]) TO authenticated;
ALTER TABLE public.order_contacts ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "contacts_read_customer_assigned_courier_admin" ON public.order_contacts;
REVOKE ALL ON TABLE public.order_contacts FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION public.get_order_contacts(uuid[]) IS
  'Returns names to order participants and active staff; phone numbers only to active admins and super admins. Excludes soft-deleted orders.';
