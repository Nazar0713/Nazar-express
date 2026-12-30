-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220173353
-- recorded name: change_delivery_code_to_four_digits
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

CREATE OR REPLACE FUNCTION public.request_delivery_confirmation(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_order public.orders%rowtype;
  v_code text;
  v_bytes bytea;
  v_number bigint;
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
    RAISE EXCEPTION 'Tasdiqlash kodi faqat buyurtma yo‘lda bo‘lganda so‘raladi.';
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

  RETURN jsonb_build_object('success', true, 'status', 'awaiting_confirmation');
END;
$function$;

CREATE OR REPLACE FUNCTION public.confirm_delivery_code(p_order_id uuid, p_code text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_order public.orders%rowtype;
  v_code public.delivery_codes%rowtype;
  v_normalized text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_normalized := trim(coalesce(p_code, ''));
  IF v_normalized !~ '^[0-9]{4}$' THEN
    RETURN jsonb_build_object('success', false, 'message', '4 xonali kod noto‘g‘ri');
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  END IF;

  IF v_order.courier_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Only the assigned courier can confirm delivery';
  END IF;

  IF v_order.status <> 'awaiting_confirmation'::public.order_status THEN
    RETURN jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  END IF;

  SELECT * INTO v_code
  FROM public.delivery_codes
  WHERE order_id = p_order_id
  FOR UPDATE;

  IF NOT FOUND OR v_code.consumed_at IS NOT NULL
     OR v_code.expires_at <= pg_catalog.now() OR v_code.attempts >= 5 THEN
    RETURN jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
  END IF;

  UPDATE public.delivery_codes
  SET attempts = attempts + 1
  WHERE order_id = p_order_id;

  IF v_code.code_hash <> encode(extensions.digest(v_normalized, 'sha256'), 'hex') THEN
    RETURN jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  END IF;

  UPDATE public.delivery_codes
  SET consumed_at = pg_catalog.now()
  WHERE order_id = p_order_id;

  UPDATE public.orders
  SET status = 'completed'::public.order_status,
      updated_at = pg_catalog.now()
  WHERE id = p_order_id;

  INSERT INTO public.order_events(order_id, actor_id, status, note)
  VALUES (p_order_id, auth.uid(), 'completed'::public.order_status,
          '4 xonali yetkazib berish kodi bilan tasdiqlandi');

  INSERT INTO public.notifications(recipient_id, order_id, notification_type, title, body)
  VALUES (v_order.customer_id, p_order_id, 'order_status',
          'Buyurtma yetkazildi',
          'Qabul qiluvchi 4 xonali tasdiqlash kodini kiritdi. Buyurtma muvaffaqiyatli yakunlandi.');

  RETURN jsonb_build_object('success', true, 'status', 'completed');
END;
$function$;

REVOKE ALL ON FUNCTION public.request_delivery_confirmation(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.confirm_delivery_code(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid,text) TO authenticated;
