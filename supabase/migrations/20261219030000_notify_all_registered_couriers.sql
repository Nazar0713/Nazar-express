-- Notify every registered courier when a new order is created.
-- Availability and administrator review status do not affect notification delivery.
CREATE OR REPLACE FUNCTION public.notify_active_couriers_new_order()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET row_security = off
AS $function$
BEGIN
  INSERT INTO public.notifications (
    recipient_id,
    order_id,
    notification_type,
    title,
    body
  )
  SELECT
    p.id,
    NEW.id,
    'new_order',
    'Yangi buyurtma',
    'Yangi yetkazib berish buyurtmasi mavjud.'
  FROM public.profiles p
  WHERE p.role = 'courier'::public.app_role
  ON CONFLICT (recipient_id, order_id, notification_type)
  DO NOTHING;

  RETURN NEW;
END;
$function$;
