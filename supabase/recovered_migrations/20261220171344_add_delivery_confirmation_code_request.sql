-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220171344
-- recorded name: add_delivery_confirmation_code_request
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
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Buyurtma topilmadi.'; END IF;
  IF v_order.courier_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Faqat biriktirilgan kuryer bu amalni bajarishi mumkin.';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = auth.uid()
      AND (p.role = 'courier'::public.app_role OR p.courier_enabled = true)
      AND p.courier_review = 'approved'::public.courier_review_status
  ) THEN RAISE EXCEPTION 'Kuryer tasdiqlangan bo‘lishi kerak.'; END IF;
  IF v_order.status <> 'in_transit'::public.order_status THEN
    RAISE EXCEPTION 'Tasdiqlash kodi faqat buyurtma yo‘lda bo‘lganda so‘raladi.';
  END IF;
  v_code := upper(encode(extensions.gen_random_bytes(4), 'hex'));
  DELETE FROM public.delivery_codes WHERE order_id = p_order_id;
  INSERT INTO public.delivery_codes(order_id, code_hash, expires_at, attempts)
  VALUES (p_order_id, encode(extensions.digest(v_code, 'sha256'), 'hex'),
          pg_catalog.now() + interval '24 hours', 0);
  UPDATE public.orders
  SET status = 'awaiting_confirmation'::public.order_status, updated_at = pg_catalog.now()
  WHERE id = p_order_id;
  INSERT INTO public.order_events(order_id, actor_id, status, note)
  VALUES (p_order_id, auth.uid(), 'awaiting_confirmation'::public.order_status,
          'Yetkazib berish tasdiqlash kodi yuborildi');
  INSERT INTO public.notifications(recipient_id, order_id, notification_type, title, body)
  VALUES (v_order.customer_id, p_order_id, 'delivery_confirmation',
          'Yetkazib berishni tasdiqlash kodi',
          'Kuryer buyurtmani topshirmoqda. Tasdiqlash kodi: ' || v_code ||
          '. Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.');
  RETURN jsonb_build_object('success', true, 'status', 'awaiting_confirmation');
END;
$function$;
REVOKE ALL ON FUNCTION public.request_delivery_confirmation(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(uuid) TO authenticated;
