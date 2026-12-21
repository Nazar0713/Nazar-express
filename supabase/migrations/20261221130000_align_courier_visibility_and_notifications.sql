-- Align courier visibility and notifications with the agreed Nazar Express operating rules.
-- Registered couriers receive new-order notifications regardless of review/availability.
-- Couriers marked available can view open orders regardless of approval.
-- Accepting an order and progressing delivery still require administrator approval.

CREATE OR REPLACE FUNCTION public.notify_active_couriers_new_order()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET row_security = 'off'
AS $function$
BEGIN
  INSERT INTO public.notifications (
    recipient_id, order_id, notification_type, title, body
  )
  SELECT p.id, NEW.id, 'new_order', 'Yangi buyurtma',
         'Yangi yetkazib berish buyurtmasi mavjud.'
  FROM public.profiles p
  WHERE p.role = 'courier'::public.app_role
     OR p.courier_enabled = true
  ON CONFLICT (recipient_id, order_id, notification_type)
  DO NOTHING;
  RETURN NEW;
END;
$function$;

-- Open-order visibility does not require approval, only courier registration
-- and availability. Acceptance remains separately approval-gated below.
CREATE OR REPLACE FUNCTION public.is_active_courier()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
SET row_security = 'off'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND (p.role = 'courier'::public.app_role OR p.courier_enabled = true)
      AND p.is_available = true
  );
$function$;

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
     SET courier_id = auth.uid(), status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   WHERE id = p_order_id
     AND status = 'pending'::public.order_status
     AND courier_id IS NULL
  RETURNING id, courier_id, customer_id, status
       INTO v_order_id, v_courier_id, v_customer_id, v_status;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', false, 'message', 'Order is no longer available'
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
    'success', true, 'order_id', v_order_id,
    'courier_id', v_courier_id, 'status', v_status
  );
END;
$function$;

-- Registered couriers may toggle availability before review. The review gate
-- remains on order acceptance and delivery status transitions.
CREATE OR REPLACE FUNCTION public.set_courier_availability(p_available boolean)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_available IS NULL THEN
    RAISE EXCEPTION 'Availability value is required';
  END IF;

  UPDATE public.profiles
     SET is_available = p_available, updated_at = pg_catalog.now()
   WHERE id = v_uid
     AND (role = 'courier'::public.app_role OR courier_enabled = true);

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Avval kuryer sifatida ro‘yxatdan o‘ting';
  END IF;

  RETURN pg_catalog.jsonb_build_object('success', true, 'is_available', p_available);
END;
$function$;

REVOKE ALL ON FUNCTION public.is_active_courier() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_active_courier() TO authenticated;
REVOKE ALL ON FUNCTION public.accept_order(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_order(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.set_courier_availability(boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_courier_availability(boolean) TO authenticated;
