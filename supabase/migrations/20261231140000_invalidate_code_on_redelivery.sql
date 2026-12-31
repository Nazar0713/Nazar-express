-- Invalidate any previous delivery confirmation whenever an order is put back in transit.
-- This prevents a consumed code from an earlier delivery attempt authorizing a later handoff.
-- Apply only after the staging schema baseline has been restored and reviewed.

CREATE OR REPLACE FUNCTION public.enforce_customer_delivery_code_on_completion()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_requires_code boolean;
BEGIN
  -- A new in-transit cycle must never inherit a code from a previous cycle.
  IF NEW.status = 'in_transit'::public.order_status
     AND OLD.status IS DISTINCT FROM NEW.status THEN
    DELETE FROM public.delivery_codes
     WHERE order_id = NEW.id;

    RETURN NEW;
  END IF;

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

COMMENT ON FUNCTION public.enforce_customer_delivery_code_on_completion() IS
  'Requires a consumed customer delivery code before completion and clears prior codes when an order re-enters transit.';
