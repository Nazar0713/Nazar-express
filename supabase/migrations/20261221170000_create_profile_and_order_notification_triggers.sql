-- Create the application profile automatically after Supabase Auth signup.
-- This is required for every authenticated customer/courier flow.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.profiles (id, role)
  VALUES (
    NEW.id,
    'customer'::public.app_role
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO authenticated;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.handle_new_user();

-- Notify registered couriers only when an order is actually inserted.
DROP TRIGGER IF EXISTS on_order_created_notify_couriers ON public.orders;
CREATE TRIGGER on_order_created_notify_couriers
AFTER INSERT ON public.orders
FOR EACH ROW
WHEN (NEW.status = 'pending'::public.order_status)
EXECUTE FUNCTION public.notify_active_couriers_new_order();
