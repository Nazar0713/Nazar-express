-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261221110043
-- recorded name: align_profile_phone_validation
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

CREATE OR REPLACE FUNCTION public.update_my_profile(
  p_full_name text,
  p_phone text DEFAULT NULL::text,
  p_city text DEFAULT NULL::text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_name text := pg_catalog.btrim(coalesce(p_full_name, ''));
  v_phone text := nullif(pg_catalog.btrim(coalesce(p_phone, '')), '');
  v_city text := nullif(pg_catalog.btrim(coalesce(p_city, '')), '');
  v_digits text := pg_catalog.regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF pg_catalog.length(v_name) NOT BETWEEN 2 AND 100 THEN
    RAISE EXCEPTION 'Ism-familiya 2–100 belgi oralig‘ida bo‘lishi kerak';
  END IF;
  IF v_phone IS NOT NULL AND pg_catalog.length(v_digits) NOT BETWEEN 9 AND 15 THEN
    RAISE EXCEPTION 'Telefon raqami 9–15 ta raqamdan iborat bo‘lishi kerak';
  END IF;
  IF v_city IS NOT NULL AND pg_catalog.length(v_city) NOT BETWEEN 2 AND 100 THEN
    RAISE EXCEPTION 'Shahar nomi 2–100 belgi oralig‘ida bo‘lishi kerak';
  END IF;

  UPDATE public.profiles
     SET full_name = v_name,
         phone = v_phone,
         city = v_city,
         updated_at = pg_catalog.now()
   WHERE id = (SELECT auth.uid());
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;
  RETURN pg_catalog.jsonb_build_object('success', true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.register_as_courier(
  p_full_name text,
  p_phone text,
  p_city text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_was_enabled boolean;
  v_digits text := pg_catalog.regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  v_name text := pg_catalog.btrim(coalesce(p_full_name, ''));
  v_city text := pg_catalog.btrim(coalesce(p_city, ''));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF pg_catalog.length(v_name) NOT BETWEEN 2 AND 100 THEN
    RAISE EXCEPTION 'Ism-familiya 2–100 belgi oralig‘ida bo‘lishi kerak';
  END IF;
  IF pg_catalog.length(v_digits) NOT BETWEEN 9 AND 15 THEN
    RAISE EXCEPTION 'Telefon raqami 9–15 ta raqamdan iborat bo‘lishi kerak';
  END IF;
  IF pg_catalog.length(v_city) NOT BETWEEN 2 AND 100 THEN
    RAISE EXCEPTION 'Shahar nomi 2–100 belgi oralig‘ida bo‘lishi kerak';
  END IF;

  SELECT p.courier_enabled INTO v_was_enabled
    FROM public.profiles p
   WHERE p.id = v_uid AND p.role <> 'admin'::public.app_role
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profil topilmadi yoki bu amal uchun ruxsat yo‘q';
  END IF;

  UPDATE public.profiles
     SET courier_enabled = true,
         full_name = v_name,
         phone = pg_catalog.btrim(p_phone),
         city = v_city,
         courier_review = CASE
           WHEN coalesce(v_was_enabled, false) THEN courier_review
           ELSE 'pending'::public.courier_review_status
         END,
         is_available = CASE
           WHEN coalesce(v_was_enabled, false) THEN is_available
           ELSE false
         END,
         updated_at = pg_catalog.now()
   WHERE id = v_uid;

  RETURN pg_catalog.jsonb_build_object(
    'success', true,
    'role', 'customer',
    'courier_enabled', true,
    'is_available', (SELECT p.is_available FROM public.profiles p WHERE p.id = v_uid),
    'review', (SELECT p.courier_review::text FROM public.profiles p WHERE p.id = v_uid)
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.update_my_profile(text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile(text,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.register_as_courier(text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_as_courier(text,text,text) TO authenticated;
