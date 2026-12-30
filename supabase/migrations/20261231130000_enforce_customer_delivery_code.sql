-- Enforce the customer's delivery-code preference at the database boundary.
-- Apply only after the staging schema baseline is restored and reviewed.

CREATE OR REPLACE FUNCTION public.enforce_customer_delivery_code_on_completion()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_requires_code boolean;
BEGIN
  IF NEW.status = 'completed'::public.order_status
     AND OLD.status IS DISTINCT FROM NEW.status THEN
    SELECT p.requires_delivery_code
      INTO v_requires_code
      FROM public.profiles p
     WHERE p.id = NEW.customer_id;

    IF COALESCE(v_requires_code, true) THEN
      IF NOT EXISTS (
        SELECT 1
          FROM public.delivery_codes dc
         WHERE dc.order_id = NEW.id
           AND dc.consumed_at IS NOT NULL
      ) THEN
        RAISE EXCEPTION 'Qabul qiluvchining 4 raqamli tasdiqlash kodi talab qilinadi.';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS orders_require_customer_delivery_code
  ON public.orders;

CREATE TRIGGER orders_require_customer_delivery_code
BEFORE UPDATE OF status ON public.orders
FOR EACH ROW
EXECUTE FUNCTION public.enforce_customer_delivery_code_on_completion();

-- These RPCs are called by the authenticated assigned courier.
REVOKE ALL ON FUNCTION public.request_delivery_confirmation(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(uuid)
  TO authenticated;

REVOKE ALL ON FUNCTION public.confirm_delivery_code(uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid, text)
  TO authenticated;
