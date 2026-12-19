-- Harden the atomic order-acceptance RPC.
-- Active availability is required; admin review approval is not.
CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_order_id uuid;
  v_courier_id uuid;
  v_status public.order_status;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT public.is_active_courier() THEN
    RAISE EXCEPTION 'Courier is not active and available';
  END IF;

  UPDATE public.orders
     SET courier_id = auth.uid(),
         status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   WHERE id = p_order_id
     AND status = 'pending'::public.order_status
     AND courier_id IS NULL
  RETURNING id, courier_id, status
       INTO v_order_id, v_courier_id, v_status;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', false,
      'message', 'Order is no longer available'
    );
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'courier_id', v_courier_id,
    'status', v_status
  );
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.accept_order(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_order(uuid) TO authenticated;
