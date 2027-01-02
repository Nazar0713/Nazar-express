-- Remove the hard five-attempt ceiling for courier delivery confirmation.
-- Wrong codes remain retryable indefinitely, with a short per-order cooldown to
-- reduce automated guessing against the four-digit code.
-- Apply only in restored isolated staging after review; never directly in Production.

ALTER TABLE public.delivery_codes
  ADD COLUMN IF NOT EXISTS last_attempt_at timestamptz;

CREATE OR REPLACE FUNCTION public.confirm_delivery_code(
  p_order_id uuid,
  p_code text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $confirm$
DECLARE
  v_order public.orders%rowtype;
  v_code public.delivery_codes%rowtype;
  v_normalized text;
  v_hmac_secret text;
  v_candidate_hash text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = auth.uid()
      AND (p.role = 'courier'::public.app_role OR p.courier_enabled = true)
      AND p.courier_review = 'approved'::public.courier_review_status
  ) THEN
    RAISE EXCEPTION 'Faqat tasdiqlangan kuryer tasdiqlash kodini kiritishi mumkin.';
  END IF;

  v_normalized := pg_catalog.trim(COALESCE(p_code, ''));
  IF v_normalized !~ '^[0-9]{4}$' THEN
    RETURN jsonb_build_object('success', false, 'message', 'Kod noto‘g‘ri');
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
     OR v_code.expires_at <= pg_catalog.now() THEN
    RETURN jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki ishlatilgan');
  END IF;

  -- No fixed attempt cap: allow another attempt after a short cooldown.
  IF v_code.last_attempt_at IS NOT NULL
     AND v_code.last_attempt_at > pg_catalog.now() - interval '2 seconds' THEN
    RETURN jsonb_build_object(
      'success', false,
      'message', 'Iltimos, qayta urinishdan oldin 2 soniya kuting.',
      'retry_after_seconds', 2
    );
  END IF;

  IF v_code.hash_version = 'hmac-sha256-v1' THEN
    SELECT decrypted_secret
      INTO v_hmac_secret
      FROM vault.decrypted_secrets
     WHERE name = 'nazar_delivery_code_hmac_v1';

    IF v_hmac_secret IS NULL OR length(v_hmac_secret) < 64 THEN
      RAISE EXCEPTION 'Delivery confirmation security key is unavailable.';
    END IF;

    v_candidate_hash := encode(
      extensions.hmac(convert_to(v_normalized, 'UTF8'), convert_to(v_hmac_secret, 'UTF8'), 'sha256'),
      'hex'
    );
  ELSIF v_code.hash_version = 'sha256' THEN
    -- Compatibility for legacy codes until their existing expiry.
    v_candidate_hash := encode(extensions.digest(v_normalized, 'sha256'), 'hex');
  ELSE
    RAISE EXCEPTION 'Unsupported delivery-code hash version.';
  END IF;

  UPDATE public.delivery_codes
     SET attempts = attempts + 1,
         last_attempt_at = pg_catalog.now()
   WHERE order_id = p_order_id;

  IF v_code.code_hash <> v_candidate_hash THEN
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
          'Yetkazib berish kodi bilan tasdiqlandi');

  INSERT INTO public.notifications(recipient_id, order_id, notification_type, title, body)
  VALUES (v_order.customer_id, p_order_id, 'order_status',
          'Buyurtma yetkazildi',
          'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma muvaffaqiyatli yakunlandi.');

  RETURN jsonb_build_object('success', true, 'status', 'completed');
END;
$confirm$;

REVOKE ALL ON FUNCTION public.confirm_delivery_code(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid, text) TO authenticated;

COMMENT ON COLUMN public.delivery_codes.last_attempt_at IS
  'Timestamp of the most recent courier confirmation attempt; used for short retry cooldown without a fixed attempt ceiling.';
