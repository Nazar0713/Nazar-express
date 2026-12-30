-- Ensure deleted orders cannot be accepted, even if a stale client submits an ID.
-- Preserve the existing approval, availability, event and notification behavior.
CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_order_id uuid;
  v_courier_id uuid;
  v_customer_id uuid;
  v_status public.order_status;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT public.is_approved_available_courier() THEN
    RAISE EXCEPTION 'Courier must be approved and available to accept orders';
  END IF;

  UPDATE public.orders
     SET courier_id = auth.uid(),
         status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   WHERE id = p_order_id
     AND deleted_at IS NULL
     AND status = 'pending'::public.order_status
     AND courier_id IS NULL
  RETURNING id, courier_id, customer_id, status
       INTO v_order_id, v_courier_id, v_customer_id, v_status;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', false,
      'message', 'Order is no longer available'
    );
  END IF;

  INSERT INTO public.order_events(order_id, actor_id, status, note)
  VALUES (v_order_id, auth.uid(), v_status,
          'Buyurtma kuryer tomonidan qabul qilindi');

  INSERT INTO public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  VALUES (v_customer_id, v_order_id, 'order_status', 'Kuryer biriktirildi',
          'Buyurtmangizni kuryer qabul qildi va yetkazishga tayyorlanmoqda.');

  RETURN pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'courier_id', v_courier_id,
    'status', v_status
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.accept_order(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_order(uuid) TO authenticated;
