-- Narrow SECURITY DEFINER RPC for order contact data.
-- The caller receives contacts only for non-deleted orders where they are the
-- customer, the assigned courier, or an active administrator.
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
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_order_ids IS NULL THEN
    RAISE EXCEPTION 'Order IDs are required';
  END IF;

  IF pg_catalog.cardinality(p_order_ids) > 100 THEN
    RAISE EXCEPTION 'At most 100 order IDs may be requested at once';
  END IF;

  RETURN QUERY
  SELECT
    oc.order_id,
    oc.sender_name,
    oc.sender_phone,
    oc.recipient_name,
    oc.recipient_phone
  FROM public.order_contacts AS oc
  JOIN public.orders AS o
    ON o.id = oc.order_id
  WHERE oc.order_id = ANY (p_order_ids)
    AND o.deleted_at IS NULL
    AND (
      o.customer_id = v_user_id
      OR o.courier_id = v_user_id
      OR public.is_admin()
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_order_contacts(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_order_contacts(uuid[]) TO authenticated;

COMMENT ON FUNCTION public.get_order_contacts(uuid[]) IS
  'Returns order contact details only to the order customer, assigned courier, or active administrator; excludes soft-deleted orders and caps batches at 100.';
