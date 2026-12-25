-- Harden the auth user trigger against search_path object shadowing.
-- All referenced relations are schema-qualified, so an empty search_path is safe.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.profiles (
    id,
    role,
    full_name,
    phone,
    preferred_language
  )
  VALUES (
    NEW.id,
    'customer',
    COALESCE(
      NULLIF(NEW.raw_user_meta_data ->> 'full_name', ''),
      'Foydalanuvchi'
    ),
    COALESCE(
      NULLIF(NEW.phone, ''),
      NULLIF(NEW.raw_user_meta_data ->> 'phone', '')
    ),
    COALESCE(
      NULLIF(NEW.raw_user_meta_data ->> 'preferred_language', ''),
      'uz'
    )
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$function$;
