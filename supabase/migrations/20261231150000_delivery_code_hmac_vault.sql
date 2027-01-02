-- Upgrade four-digit delivery-code storage from plain SHA-256 to keyed HMAC-SHA-256.
-- Existing unexpired SHA-256 rows remain verifiable until their normal expiry (max 24h).
-- New codes are always stored as HMAC-SHA-256 using a dedicated Supabase Vault secret.
-- Apply only after the staging schema baseline has been restored and reviewed.

ALTER TABLE public.delivery_codes
  ADD COLUMN IF NOT EXISTS hash_version text NOT NULL DEFAULT 'sha256';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
      FROM pg_catalog.pg_constraint c
      JOIN pg_catalog.pg_class t ON t.oid = c.conrelid
      JOIN pg_catalog.pg_namespace n ON n.oid = t.relnamespace
     WHERE n.nspname = 'public'
       AND t.relname = 'delivery_codes'
       AND c.conname = 'delivery_codes_hash_version_check'
  ) THEN
    ALTER TABLE public.delivery_codes
      ADD CONSTRAINT delivery_codes_hash_version_check
      CHECK (hash_version IN ('sha256', 'hmac-sha256-v1'));
  END IF;
END;
$$;

-- Generate a unique 256-bit secret inside the database; never put it in Git or Flutter.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM vault.decrypted_secrets
     WHERE name = 'nazar_delivery_code_hmac_v1'
  ) THEN
    PERFORM vault.create_secret(
      encode(extensions.gen_random_bytes(32), 'hex'),
      'nazar_delivery_code_hmac_v1',
      'Dedicated HMAC key for four-digit Nazar Express delivery confirmation codes'
    );
  END IF;
END;
$$;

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
  v_hmac_secret text;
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

  SELECT decrypted_secret
    INTO v_hmac_secret
    FROM vault.decrypted_secrets
   WHERE name = 'nazar_delivery_code_hmac_v1';

  IF v_hmac_secret IS NULL OR length(v_hmac_secret) < 64 THEN
    RAISE EXCEPTION 'Delivery confirmation security key is unavailable.';
  END IF;

  v_bytes := extensions.gen_random_bytes(4);
  v_number :=
      (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes, 3)::bigint;
  v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

  DELETE FROM public.delivery_codes WHERE order_id = p_order_id;
  INSERT INTO public.delivery_codes(order_id, code_hash, hash_version, expires_at, attempts)
  VALUES (
    p_order_id,
    encode(extensions.hmac(convert_to(v_code, 'UTF8'), convert_to(v_hmac_secret, 'UTF8'), 'sha256'), 'hex'),
    'hmac-sha256-v1',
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
     OR v_code.expires_at <= pg_catalog.now() OR v_code.attempts >= 5 THEN
    RETURN jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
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
    -- Temporary compatibility for codes created before this migration; expiry remains enforced.
    v_candidate_hash := encode(extensions.digest(v_normalized, 'sha256'), 'hex');
  ELSE
    RAISE EXCEPTION 'Unsupported delivery-code hash version.';
  END IF;

  UPDATE public.delivery_codes
     SET attempts = attempts + 1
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

REVOKE ALL ON FUNCTION public.request_delivery_confirmation(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.confirm_delivery_code(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(uuid, text) TO authenticated;

COMMENT ON COLUMN public.delivery_codes.hash_version IS
  'Hash format: sha256 for legacy expiring codes, hmac-sha256-v1 for new Vault-keyed codes.';
