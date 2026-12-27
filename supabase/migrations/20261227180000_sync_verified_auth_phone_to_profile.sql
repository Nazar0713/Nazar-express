CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.profiles (id, role, phone)
  VALUES (
    NEW.id,
    'customer'::public.app_role,
    CASE
      WHEN NEW.phone_confirmed_at IS NOT NULL
      THEN nullif(pg_catalog.btrim(NEW.phone), '')
      ELSE NULL
    END
  )
  ON CONFLICT (id) DO UPDATE
    SET phone = EXCLUDED.phone,
        updated_at = pg_catalog.now();
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_auth_user_phone_confirmed ON auth.users;
CREATE TRIGGER on_auth_user_phone_confirmed
AFTER UPDATE OF phone, phone_confirmed_at ON auth.users
FOR EACH ROW
WHEN (NEW.phone_confirmed_at IS NOT NULL)
EXECUTE FUNCTION public.handle_new_user();
