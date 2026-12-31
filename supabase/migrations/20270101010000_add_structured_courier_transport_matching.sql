-- Nazar Express transport matching (draft migration; validate on a restored staging baseline before apply).
-- Adds a structured transport category for couriers and orders. No Production application is authorized by this commit.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS courier_vehicle_type text;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS required_vehicle_type text,
  ADD COLUMN IF NOT EXISTS allow_unknown_vehicle boolean NOT NULL DEFAULT true;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND conname = 'profiles_courier_vehicle_type_check'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_courier_vehicle_type_check
      CHECK (courier_vehicle_type IS NULL OR courier_vehicle_type IN
        ('walking','scooter','small','medium','truck'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.orders'::regclass
      AND conname = 'orders_required_vehicle_type_check'
  ) THEN
    ALTER TABLE public.orders
      ADD CONSTRAINT orders_required_vehicle_type_check
      CHECK (required_vehicle_type IS NULL OR required_vehicle_type IN
        ('walking','scooter','small','medium','truck'));
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.set_my_courier_vehicle(p_vehicle_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_vehicle_type IS NOT NULL AND p_vehicle_type NOT IN
      ('walking','scooter','small','medium','truck') THEN
    RAISE EXCEPTION 'Transport turi noto‘g‘ri';
  END IF;

  UPDATE public.profiles
     SET courier_vehicle_type = p_vehicle_type,
         updated_at = pg_catalog.now()
   WHERE id = v_uid
     AND (role = 'courier'::public.app_role OR courier_enabled = true);

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Avval kuryer sifatida ro‘yxatdan o‘ting';
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'success', true, 'courier_vehicle_type', p_vehicle_type
  );
END;
$function$;

-- Wrapper preserves the established create_order validation and code-generation flow.
CREATE OR REPLACE FUNCTION public.create_order_with_transport(
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text,
  p_weight_grams integer DEFAULT NULL,
  p_vehicle_type text DEFAULT NULL,
  p_allow_unknown_vehicle boolean DEFAULT true
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_result jsonb;
  v_order_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_vehicle_type IS NOT NULL AND p_vehicle_type NOT IN
      ('walking','scooter','small','medium','truck') THEN
    RAISE EXCEPTION 'Transport turi noto‘g‘ri';
  END IF;
  IF p_vehicle_type = 'walking' AND p_weight_grams IS NOT NULL
      AND p_weight_grams > 20000 THEN
    RAISE EXCEPTION 'Piyoda yetkazishi uchun yuk 20 kg dan oshmasligi kerak';
  END IF;
  IF p_vehicle_type = 'scooter' AND p_weight_grams IS NOT NULL
      AND p_weight_grams > 50000 THEN
    RAISE EXCEPTION 'Skuter yetkazishi uchun yuk 50 kg dan oshmasligi kerak';
  END IF;

  v_result := public.create_order(
    p_pickup_address, p_destination_address, p_parcel_description,
    p_sender_name, p_sender_phone, p_recipient_name, p_recipient_phone,
    p_weight_grams
  );

  IF coalesce((v_result ->> 'success')::boolean, false) IS NOT TRUE THEN
    RETURN v_result;
  END IF;

  v_order_id := (v_result ->> 'order_id')::uuid;
  UPDATE public.orders
     SET required_vehicle_type = p_vehicle_type,
         allow_unknown_vehicle = coalesce(p_allow_unknown_vehicle, true)
   WHERE id = v_order_id
     AND customer_id = v_uid;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Buyurtma transport ma’lumotlari saqlanmadi';
  END IF;

  RETURN v_result || pg_catalog.jsonb_build_object(
    'required_vehicle_type', p_vehicle_type,
    'allow_unknown_vehicle', coalesce(p_allow_unknown_vehicle, true)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_order public.orders%ROWTYPE;
  v_courier_vehicle text;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  -- A customer account may also be a registered courier. Do not require
  -- role='courier' alone: courier_enabled is the supported dual-role flag.
  IF NOT EXISTS (
    SELECT 1
      FROM public.profiles p
     WHERE p.id = (SELECT auth.uid())
       AND (p.role = 'courier'::public.app_role OR p.courier_enabled = true)
       AND p.courier_review = 'approved'::public.courier_review_status
       AND p.is_available = true
  ) THEN
    RAISE EXCEPTION 'Courier must be registered, approved and available to accept orders';
  END IF;

  SELECT o.* INTO v_order
    FROM public.orders o
   WHERE o.id = p_order_id
   FOR UPDATE;

  IF NOT FOUND OR v_order.status <> 'pending'::public.order_status
      OR v_order.courier_id IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', false, 'message', 'Order is no longer available'
    );
  END IF;

  SELECT p.courier_vehicle_type INTO v_courier_vehicle
    FROM public.profiles p
   WHERE p.id = (SELECT auth.uid());

  -- A courier without a declared vehicle may accept only when the customer
  -- explicitly allows couriers with an unknown vehicle category.
  IF v_courier_vehicle IS NULL THEN
    IF NOT coalesce(v_order.allow_unknown_vehicle, false) THEN
      RAISE EXCEPTION 'Transport turi noma’lum kuryerlar bu buyurtmani qabul qila olmaydi';
    END IF;
  ELSIF v_order.required_vehicle_type IS NOT NULL
      AND v_courier_vehicle <> v_order.required_vehicle_type THEN
    RAISE EXCEPTION 'Bu buyurtma sizning transport turingizga mos emas';
  END IF;

  UPDATE public.orders
     SET courier_id = (SELECT auth.uid()),
         status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   WHERE id = p_order_id
     AND status = 'pending'::public.order_status
     AND courier_id IS NULL;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object(
      'success', false, 'message', 'Order is no longer available'
    );
  END IF;

  INSERT INTO public.order_events(order_id, actor_id, status, note)
  VALUES (p_order_id, (SELECT auth.uid()), 'assigned'::public.order_status,
          'Buyurtma mos transportli kuryer tomonidan qabul qilindi');

  INSERT INTO public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  VALUES (v_order.customer_id, p_order_id, 'order_status', 'Kuryer biriktirildi',
          'Buyurtmangizni mos transportli kuryer qabul qildi.');

  RETURN pg_catalog.jsonb_build_object(
    'success', true, 'order_id', p_order_id,
    'courier_id', (SELECT auth.uid()), 'status', 'assigned'
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.set_my_courier_vehicle(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_my_courier_vehicle(text) TO authenticated;
REVOKE ALL ON FUNCTION public.create_order_with_transport(text,text,text,text,text,text,text,integer,text,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_order_with_transport(text,text,text,text,text,text,text,integer,text,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.accept_order(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_order(uuid) TO authenticated;
