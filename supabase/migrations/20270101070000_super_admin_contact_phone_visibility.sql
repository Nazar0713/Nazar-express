-- Super Admin controls which active staff members may view order contact phone numbers.
CREATE TABLE IF NOT EXISTS public.admin_contact_phone_access (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  granted_by uuid NOT NULL REFERENCES auth.users(id),
  granted_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.admin_contact_phone_access ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.admin_contact_phone_access FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.revoke_contact_phone_access_on_staff_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid;
BEGIN
  IF TG_OP = 'DELETE' THEN
    v_user_id := OLD.user_id;
  ELSE
    v_user_id := NEW.user_id;
  END IF;

  IF TG_OP = 'DELETE' THEN
    DELETE FROM public.admin_contact_phone_access WHERE user_id = v_user_id;
  ELSIF NEW.is_active IS DISTINCT FROM true
     OR NEW.staff_role NOT IN ('admin', 'operator', 'supervisor') THEN
    DELETE FROM public.admin_contact_phone_access WHERE user_id = v_user_id;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS revoke_contact_phone_access_after_staff_change
  ON public.admin_memberships;
CREATE TRIGGER revoke_contact_phone_access_after_staff_change
AFTER UPDATE OR DELETE
ON public.admin_memberships
FOR EACH ROW
EXECUTE FUNCTION public.revoke_contact_phone_access_on_staff_change();

CREATE OR REPLACE FUNCTION public.super_admin_list_contact_phone_access()
RETURNS TABLE (user_id uuid, granted_at timestamptz, granted_by uuid)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT public.has_staff_role(ARRAY['super_admin']::text[]) THEN
    RAISE EXCEPTION 'Super Admin access required';
  END IF;

  RETURN QUERY
  SELECT a.user_id, a.granted_at, a.granted_by
  FROM public.admin_contact_phone_access AS a
  JOIN public.admin_memberships AS m ON m.user_id = a.user_id
  WHERE m.is_active = true
    AND m.staff_role IN ('admin', 'operator', 'supervisor')
  ORDER BY a.granted_at DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.super_admin_set_contact_phone_access(
  p_user_id uuid,
  p_can_view_phones boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := (SELECT auth.uid());
  v_role text;
BEGIN
  IF v_actor IS NULL OR NOT public.has_staff_role(ARRAY['super_admin']::text[]) THEN
    RAISE EXCEPTION 'Super Admin access required';
  END IF;

  IF p_user_id IS NULL OR p_user_id = v_actor THEN
    RAISE EXCEPTION 'Select another active staff member';
  END IF;

  SELECT m.staff_role INTO v_role
  FROM public.admin_memberships AS m
  WHERE m.user_id = p_user_id AND m.is_active = true;

  IF v_role IS NULL OR v_role NOT IN ('admin', 'operator', 'supervisor') THEN
    RAISE EXCEPTION 'Target must be an active admin, operator, or supervisor';
  END IF;

  IF p_can_view_phones THEN
    INSERT INTO public.admin_contact_phone_access(user_id, granted_by)
    VALUES (p_user_id, v_actor)
    ON CONFLICT (user_id) DO UPDATE
      SET granted_by = EXCLUDED.granted_by, granted_at = now();
  ELSE
    DELETE FROM public.admin_contact_phone_access WHERE user_id = p_user_id;
  END IF;

  INSERT INTO public.admin_audit_logs(actor_id, action, target_user_id, details)
  VALUES (
    v_actor,
    CASE WHEN p_can_view_phones
      THEN 'contact_phone_access_granted'
      ELSE 'contact_phone_access_revoked'
    END,
    p_user_id,
    pg_catalog.jsonb_build_object('can_view_phones', p_can_view_phones)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_order_contacts(p_order_ids uuid[])
RETURNS TABLE (
  order_id uuid,
  sender_name text,
  sender_phone text,
  recipient_name text,
  recipient_phone text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_can_view_all_contacts boolean;
  v_can_view_phones boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF COALESCE(pg_catalog.cardinality(p_order_ids), 0) > 100 THEN
    RAISE EXCEPTION 'At most 100 order IDs may be requested';
  END IF;

  v_can_view_all_contacts := public.has_staff_role(
    ARRAY['super_admin','admin','operator','supervisor']::text[]
  );
  v_can_view_phones :=
    public.has_staff_role(ARRAY['super_admin']::text[])
    OR (
      public.has_staff_role(ARRAY['admin','operator','supervisor']::text[])
      AND EXISTS (
        SELECT 1
        FROM public.admin_contact_phone_access AS a
        WHERE a.user_id = v_uid
      )
    );

  RETURN QUERY
  SELECT
    oc.order_id,
    oc.sender_name,
    CASE WHEN v_can_view_phones THEN oc.sender_phone ELSE NULL::text END,
    oc.recipient_name,
    CASE WHEN v_can_view_phones THEN oc.recipient_phone ELSE NULL::text END
  FROM public.order_contacts AS oc
  JOIN public.orders AS o ON o.id = oc.order_id
  WHERE oc.order_id = ANY(COALESCE(p_order_ids, ARRAY[]::uuid[]))
    AND o.deleted_at IS NULL
    AND (
      o.customer_id = v_uid
      OR o.courier_id = v_uid
      OR v_can_view_all_contacts
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.super_admin_list_contact_phone_access() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.super_admin_set_contact_phone_access(uuid, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_order_contacts(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.super_admin_list_contact_phone_access() TO authenticated;
GRANT EXECUTE ON FUNCTION public.super_admin_set_contact_phone_access(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_order_contacts(uuid[]) TO authenticated;

COMMENT ON TABLE public.admin_contact_phone_access IS
  'Allowlist controlled only by Super Admin; listed active staff may view order contact phone numbers.';
