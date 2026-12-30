-- Customer preference for the four-digit delivery confirmation code.
-- Apply only after the staging schema baseline has been restored and reviewed.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS requires_delivery_code boolean NOT NULL DEFAULT true;

CREATE OR REPLACE FUNCTION public.set_customer_delivery_code_preference(p_enabled boolean)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'Authentication required');
  END IF;

  UPDATE public.profiles
  SET requires_delivery_code = p_enabled,
      updated_at = now()
  WHERE id = v_user_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'Profile not found');
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'requires_delivery_code', p_enabled
  );
END;
$$;

REVOKE ALL ON FUNCTION public.set_customer_delivery_code_preference(boolean)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_customer_delivery_code_preference(boolean)
  TO authenticated;

COMMENT ON COLUMN public.profiles.requires_delivery_code IS
  'Customer preference: require a four-digit recipient confirmation code before delivery completion.';
