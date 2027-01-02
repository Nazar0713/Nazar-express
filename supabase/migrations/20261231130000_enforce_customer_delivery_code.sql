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

-- Respect the customer's preference when the courier hands over the parcel.
CREATE OR REPLACE FUNCTION public.request_delivery_confirmation(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $request$
DECLARE
  v_order public.orders%rowtype;
  v_code text;
  v_bytes bytea;
  v_number bigint;
  v_requires_code boolean;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_order
    FROM public.orders
   WHERE id = p_order_id
   FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Buyurtma topilmadi.'; END IF;
  IF v_order.courier_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Faqat biriktirilgan kuryer bu amalni bajarishi mumkin.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = auth.uid()
      AND (p.role = 'courier'::public.app_role OR p.courier_enabled = true)
      AND p.courier_review = 'approved'::public.courier_review_status
  ) THEN
    RAISE EXCEPTION 'Kuryer tasdiqlangan bo‘lishi kerak.';
  END IF;

  IF v_order.status <> 'in_transit'::public.order_status THEN
    RAISE EXCEPTION 'Tasdiqlash faqat buyurtma yo‘lda bo‘lganda so‘raladi.';
  END IF;

  SELECT COALESCE(p.requires_delivery_code, true)
    INTO v_requires_code
    FROM public.profiles p
   WHERE p.id = v_order.customer_id;

  IF COALESCE(v_requires_code, true) = false THEN
    UPDATE public.orders
       SET status = 'completed'::public.order_status,
           updated_at = pg_catalog.now()
     WHERE id = p_order_id;

    INSERT INTO public.order_events(order_id, actor_id, status, note)
    VALUES (p_order_id, auth.uid(), 'completed'::public.order_status,
            'Buyurtma mijoz sozlamasiga muvofiq kodsiz yakunlandi');

    INSERT INTO public.notifications(recipient_id, order_id, notification_type, title, body)
    VALUES (v_order.customer_id, p_order_id, 'order_status',
            'Buyurtma yetkazildi',
            'Buyurtma qabul qiluvchiga topshirildi va yakunlandi.');

    RETURN jsonb_build_object('success', true, 'status', 'completed',
                              'requires_delivery_code', false);
  END IF;

  v_bytes := extensions.gen_random_bytes(4);
  v_number :=
      (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes, 3)::bigint;
  v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

  DELETE FROM public.delivery_codes WHERE order_id = p_order_id;
  INSERT INTO public.delivery_codes(order_id, code_hash, expires_at, attempts)
  VALUES (
    p_order_id,
    encode(extensions.digest(v_code, 'sha256'), 'hex'),
    pg_catalog.now() + interval '24 hours',
    0
  );

  UPDATE public.orders
     SET status = 'awaiting_confirmation'::public.order_status,
         updated_at = pg_catalog.now()
   WHERE id = p_order_id;

  INSERT INTO public.order_events(order_id, actor_id, status, note)
  VALUES (p_order_id, auth.uid(), 'awaiting_confirmation'::public.order_status,
          '4 xonali yetkazib berish tasdiqlash kodi yuborildi');

  INSERT INTO public.notifications(recipient_id, order_id, notification_type, title, body)
  VALUES (v_order.customer_id, p_order_id, 'delivery_confirmation',
          'Yetkazib berishni tasdiqlash kodi',
          'Kuryer buyurtmani topshirmoqda. 4 xonali tasdiqlash kodi: ' || v_code ||
          '. Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.');

  RETURN jsonb_build_object('success', true, 'status', 'awaiting_confirmation',
                            'requires_delivery_code', true);
END;
$request$;

-- These RPCs are called by the authenticated assigned courier.
REVOKE ALL ON FUNCTION public.request_delivery_confirmation(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(uuid)
  TO authenticated;

REVOKE ALL ON FUNCTION public.confirm_delivery_code(uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid, text)
  TO authenticated;
