-- Protect customer delivery codes at rest and reveal them only through a customer-scoped RPC.
-- Apply only after the reviewed schema baseline is restored in isolated staging.
ALTER TABLE public.delivery_codes
  ADD COLUMN IF NOT EXISTS code_ciphertext bytea;

-- Use a dedicated encryption key; never reuse the HMAC or Telegram secrets.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM vault.decrypted_secrets
     WHERE name = 'nazar_delivery_code_encryption_v1'
  ) THEN
    PERFORM vault.create_secret(
      encode(extensions.gen_random_bytes(32), 'hex'),
      'nazar_delivery_code_encryption_v1',
      'Dedicated encryption key for customer delivery confirmation codes'
    );
  END IF;
END;
$$;

-- Recreate the request RPC so the raw code is never inserted into notifications.body.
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
  v_encryption_secret text;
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

  SELECT decrypted_secret
    INTO v_encryption_secret
    FROM vault.decrypted_secrets
   WHERE name = 'nazar_delivery_code_encryption_v1';

  IF v_hmac_secret IS NULL OR length(v_hmac_secret) < 64
     OR v_encryption_secret IS NULL OR length(v_encryption_secret) < 64 THEN
    RAISE EXCEPTION 'Delivery confirmation security keys are unavailable.';
  END IF;

  v_bytes := extensions.gen_random_bytes(4);
  v_number :=
      (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes, 3)::bigint;
  v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

  DELETE FROM public.delivery_codes WHERE order_id = p_order_id;
  INSERT INTO public.delivery_codes(
    order_id, code_hash, hash_version, code_ciphertext, expires_at, attempts
  )
  VALUES (
    p_order_id,
    encode(extensions.hmac(convert_to(v_code, 'UTF8'),
                           convert_to(v_hmac_secret, 'UTF8'), 'sha256'), 'hex'),
    'hmac-sha256-v1',
    extensions.pgp_sym_encrypt(v_code, v_encryption_secret),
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
          'Kuryer buyurtmani topshirmoqda. Tasdiqlash kodini ilovada ko‘ring. '
          || 'Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.');

  RETURN jsonb_build_object('success', true, 'status', 'awaiting_confirmation',
                            'requires_delivery_code', true);
END;
$request$;

-- The customer is the only role allowed to retrieve the decrypted code.
CREATE OR REPLACE FUNCTION public.get_my_delivery_confirmation_code(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $customer_code$
DECLARE
  v_customer_id uuid;
  v_status public.order_status;
  v_ciphertext bytea;
  v_expires_at timestamptz;
  v_consumed_at timestamptz;
  v_attempts integer;
  v_encryption_secret text;
  v_plaintext text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT o.customer_id, o.status
    INTO v_customer_id, v_status
    FROM public.orders o
   WHERE o.id = p_order_id
   FOR SHARE;

  IF NOT FOUND OR v_customer_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Buyurtma topilmadi yoki ruxsat yo‘q.';
  END IF;

  IF v_status <> 'awaiting_confirmation'::public.order_status THEN
    RAISE EXCEPTION 'Kod faqat tasdiqlash kutilayotgan buyurtma uchun beriladi.';
  END IF;

  SELECT dc.code_ciphertext, dc.expires_at, dc.consumed_at, dc.attempts
    INTO v_ciphertext, v_expires_at, v_consumed_at, v_attempts
    FROM public.delivery_codes dc
   WHERE dc.order_id = p_order_id
   FOR SHARE;

  IF v_ciphertext IS NULL OR v_consumed_at IS NOT NULL
     OR v_expires_at <= pg_catalog.now() OR v_attempts >= 5 THEN
    RAISE EXCEPTION 'Tasdiqlash kodi mavjud emas yoki muddati tugagan.';
  END IF;

  SELECT decrypted_secret
    INTO v_encryption_secret
    FROM vault.decrypted_secrets
   WHERE name = 'nazar_delivery_code_encryption_v1';

  IF v_encryption_secret IS NULL OR length(v_encryption_secret) < 64 THEN
    RAISE EXCEPTION 'Delivery confirmation encryption key is unavailable.';
  END IF;

  v_plaintext := extensions.pgp_sym_decrypt(v_ciphertext, v_encryption_secret);

  IF v_plaintext !~ '^[0-9]{4}$' THEN
    RAISE EXCEPTION 'Stored delivery code is invalid.';
  END IF;

  RETURN jsonb_build_object('success', true, 'code', v_plaintext,
                            'expires_at', v_expires_at);
END;
$customer_code$;

REVOKE ALL ON FUNCTION public.get_my_delivery_confirmation_code(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_delivery_confirmation_code(uuid)
  TO authenticated;

COMMENT ON COLUMN public.delivery_codes.code_ciphertext IS
  'PGP-sym-encrypted four-digit code; decrypted only by customer-scoped RPC.';

-- Preserve customer access to every still-active plaintext-notification code
-- created before this encryption migration, including both legacy SHA-256 and
-- the intermediate HMAC version. A code is migrated only if the extracted
-- four-digit value matches its stored digest using that row's hash version.
WITH legacy_candidates AS (
  SELECT DISTINCT ON (dc.order_id)
         dc.order_id,
         (pg_catalog.regexp_match(
           n.body,
           '4 xonali tasdiqlash kodi: ([0-9]{4})'
         ))[1] AS code
    FROM public.delivery_codes dc
    JOIN public.notifications n
      ON n.order_id = dc.order_id
   WHERE dc.hash_version IN ('sha256', 'hmac-sha256-v1')
     AND dc.consumed_at IS NULL
     AND dc.expires_at > pg_catalog.now()
     AND dc.code_ciphertext IS NULL
     AND n.notification_type = 'delivery_confirmation'
     AND n.body ~ '4 xonali tasdiqlash kodi: [0-9]{4}'
     AND (
       (
         dc.hash_version = 'sha256'
         AND encode(
           extensions.digest(
             (pg_catalog.regexp_match(
               n.body,
               '4 xonali tasdiqlash kodi: ([0-9]{4})'
             ))[1],
             'sha256'
           ),
           'hex'
         ) = dc.code_hash
       )
       OR
       (
         dc.hash_version = 'hmac-sha256-v1'
         AND encode(
           extensions.hmac(
             convert_to((pg_catalog.regexp_match(
               n.body,
               '4 xonali tasdiqlash kodi: ([0-9]{4})'
             ))[1], 'UTF8'),
             convert_to((
               SELECT decrypted_secret
                 FROM vault.decrypted_secrets
                WHERE name = 'nazar_delivery_code_hmac_v1'
             ), 'UTF8'),
             'sha256'
           ),
           'hex'
         ) = dc.code_hash
       )
     )
   ORDER BY dc.order_id, n.created_at DESC
)
UPDATE public.delivery_codes dc
   SET code_ciphertext = extensions.pgp_sym_encrypt(lc.code, (
     SELECT decrypted_secret
       FROM vault.decrypted_secrets
      WHERE name = 'nazar_delivery_code_encryption_v1'
   ))
  FROM legacy_candidates lc
 WHERE dc.order_id = lc.order_id
   AND dc.code_ciphertext IS NULL;

-- Fail closed rather than redact the only customer-visible copy of any
-- unexpired, unconsumed code that could not be safely matched and encrypted.
DO $guard$
BEGIN
  IF EXISTS (
    SELECT 1
      FROM public.delivery_codes dc
     WHERE dc.hash_version IN ('sha256', 'hmac-sha256-v1')
       AND dc.consumed_at IS NULL
       AND dc.expires_at > pg_catalog.now()
       AND dc.code_ciphertext IS NULL
  ) THEN
    RAISE EXCEPTION
      'Cannot redact legacy delivery-code notifications: an active code could not be matched and encrypted. Resolve the unmatched order before retrying this migration.';
  END IF;
END;
$guard$;

-- Remove legacy plaintext from live notification rows. Old backups may still retain it.
UPDATE public.notifications
   SET body = 'Kuryer buyurtmani topshirmoqda. Tasdiqlash kodini ilovada ko‘ring. Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.'
 WHERE notification_type = 'delivery_confirmation'
   AND body LIKE '%tasdiqlash kodi:%';
