-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261221101420
-- recorded name: harden_customer_order_creation
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

-- Harden customer order creation: require a real non-staff profile and sane field bounds.
CREATE OR REPLACE FUNCTION public.create_order(
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text,
  p_weight_grams integer DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_order_id uuid;
  v_tracking_code text;
  v_delivery_code text;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = v_uid
  ) THEN
    RAISE EXCEPTION 'Foydalanuvchi profili topilmadi';
  END IF;

  IF public.is_admin() THEN
    RAISE EXCEPTION 'Administrator akkaunti orqali mijoz buyurtmasi yaratib bo‘lmaydi';
  END IF;

  IF pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address, ''))) NOT BETWEEN 5 AND 300
     OR pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address, ''))) NOT BETWEEN 5 AND 300
     OR pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description, ''))) NOT BETWEEN 2 AND 500
     OR pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name, ''))) NOT BETWEEN 2 AND 100
     OR pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name, ''))) NOT BETWEEN 2 AND 100
     OR pg_catalog.length(v_sender_digits) NOT BETWEEN 9 AND 15
     OR pg_catalog.length(v_recipient_digits) NOT BETWEEN 9 AND 15 THEN
    RAISE EXCEPTION 'Buyurtma ma’lumotlarini tekshiring: manzil, ism va telefon raqamlari to‘liq bo‘lishi kerak';
  END IF;

  IF p_weight_grams IS NOT NULL AND (p_weight_grams < 1 OR p_weight_grams > 100000) THEN
    RAISE EXCEPTION 'Jo‘natma og‘irligi 1–100000 gramm oralig‘ida bo‘lishi kerak';
  END IF;

  INSERT INTO public.orders (
    customer_id, pickup_address, destination_address,
    parcel_description, weight_grams
  )
  VALUES (
    v_uid,
    pg_catalog.btrim(p_pickup_address),
    pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description),
    p_weight_grams
  )
  RETURNING id, tracking_code INTO v_order_id, v_tracking_code;

  INSERT INTO public.order_contacts (
    order_id, sender_name, sender_phone, recipient_name, recipient_phone
  )
  VALUES (
    v_order_id,
    pg_catalog.btrim(p_sender_name),
    pg_catalog.btrim(p_sender_phone),
    pg_catalog.btrim(p_recipient_name),
    pg_catalog.btrim(p_recipient_phone)
  );

  v_delivery_code := pg_catalog.upper(
    pg_catalog.substr(encode(extensions.gen_random_bytes(5), 'hex'), 1, 8)
  );

  INSERT INTO public.delivery_codes (
    order_id, code_hash, expires_at, attempts, consumed_at
  )
  VALUES (
    v_order_id,
    encode(extensions.digest(v_delivery_code, 'sha256'), 'hex'),
    pg_catalog.now() + interval '48 hours',
    0,
    NULL
  );

  RETURN pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'tracking_code', v_tracking_code,
    'delivery_code', v_delivery_code
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.create_order(text,text,text,text,text,text,text,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_order(text,text,text,text,text,text,text,integer) TO authenticated;

