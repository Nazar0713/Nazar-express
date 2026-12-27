CREATE OR REPLACE FUNCTION public.get_order_contacts(p_order_ids uuid[])
RETURNS TABLE (
  order_id uuid,
  sender_name text,
  sender_phone text,
  recipient_name text,
  recipient_phone text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_is_staff boolean;
  v_can_view_phones boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF coalesce(pg_catalog.cardinality(p_order_ids), 0) > 100 THEN
    RAISE EXCEPTION 'Too many order IDs';
  END IF;

  v_is_staff := public.is_admin();
  v_can_view_phones := public.has_staff_role(
    ARRAY['super_admin', 'admin']::text[]
  );

  RETURN QUERY
  SELECT
    c.order_id,
    c.sender_name,
    CASE WHEN v_can_view_phones THEN c.sender_phone ELSE NULL::text END,
    c.recipient_name,
    CASE WHEN v_can_view_phones THEN c.recipient_phone ELSE NULL::text END
  FROM public.order_contacts AS c
  JOIN public.orders AS o ON o.id = c.order_id
  WHERE c.order_id = ANY(coalesce(p_order_ids, ARRAY[]::uuid[]))
    AND o.deleted_at IS NULL
    AND (
      o.customer_id = v_uid
      OR o.courier_id = v_uid
      OR v_is_staff
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_order_contacts(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_order_contacts(uuid[]) TO authenticated;

ALTER TABLE public.order_contacts ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS order_contacts_select_participants
  ON public.order_contacts;
DROP POLICY IF EXISTS contacts_read_customer_assigned_courier_admin
  ON public.order_contacts;

REVOKE ALL PRIVILEGES ON TABLE public.order_contacts
  FROM PUBLIC, anon, authenticated;
REVOKE SELECT (
  order_id,
  sender_name,
  sender_phone,
  recipient_name,
  recipient_phone
) ON TABLE public.order_contacts FROM PUBLIC, anon, authenticated;
