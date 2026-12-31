-- READ-ONLY CATALOG SNAPSHOT — NOT APPROVED FOR DIRECT RESTORE
-- Source: Nazar Express Production Supabase project gngzbkqmgmouelsvtjqo
-- Captured: 2026-12-31
-- Contains schema definitions only; no application data or secret values.
-- Requires Supabase-managed schemas/roles/auth.users and required extensions to exist first.
-- Review dependencies, grants, extension placement, ownership, and function order before any restore.
-- Do not apply to Production.


-- PUBLIC ENUM TYPES
CREATE TYPE public.app_role AS ENUM ('customer', 'courier', 'admin');

CREATE TYPE public.courier_review_status AS ENUM ('pending', 'approved', 'rejected');

CREATE TYPE public.order_status AS ENUM ('pending', 'assigned', 'picked_up', 'in_transit', 'awaiting_confirmation', 'completed', 'cancelled', 'failed');

-- PUBLIC TABLES (columns/defaults/identity)
CREATE TABLE public.admin_audit_logs (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  actor_id uuid NOT NULL,
  action text NOT NULL,
  target_user_id uuid,
  details jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.admin_memberships (
  user_id uuid NOT NULL,
  staff_role text NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.ai_agents (
  agent_key text NOT NULL,
  display_name text NOT NULL,
  role_description text NOT NULL,
  model text DEFAULT 'gpt-6.3-astra'::text NOT NULL,
  instructions text NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.ai_messages (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  task_id uuid,
  from_agent text NOT NULL,
  to_agent text NOT NULL,
  message_type text DEFAULT 'task'::text NOT NULL,
  content jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  read_at timestamp with time zone
);

CREATE TABLE public.ai_task_results (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  task_id uuid NOT NULL,
  agent_key text NOT NULL,
  result jsonb NOT NULL,
  confidence numeric(4,3),
  review_status text DEFAULT 'pending'::text NOT NULL,
  reviewed_by text,
  review_notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  reviewed_at timestamp with time zone
);

CREATE TABLE public.ai_tasks (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  task_type text NOT NULL,
  title text NOT NULL,
  input jsonb DEFAULT '{}'::jsonb NOT NULL,
  assigned_to text NOT NULL,
  requested_by text DEFAULT 'central_ai'::text NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  priority smallint DEFAULT 3 NOT NULL,
  result jsonb,
  error_message text,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  started_at timestamp with time zone,
  completed_at timestamp with time zone
);

CREATE TABLE public.delivery_codes (
  order_id uuid NOT NULL,
  code_hash text NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  attempts smallint DEFAULT 0 NOT NULL,
  consumed_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.notifications (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  recipient_id uuid NOT NULL,
  order_id uuid NOT NULL,
  notification_type text DEFAULT 'new_order'::text NOT NULL,
  title text NOT NULL,
  body text NOT NULL,
  is_read boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.order_contacts (
  order_id uuid NOT NULL,
  sender_name text NOT NULL,
  sender_phone text NOT NULL,
  recipient_name text NOT NULL,
  recipient_phone text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.order_events (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  order_id uuid NOT NULL,
  actor_id uuid,
  status order_status NOT NULL,
  note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.orders (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  tracking_code text DEFAULT upper(substr(encode(gen_random_bytes(8), 'hex'::text), 1, 10)) NOT NULL,
  customer_id uuid NOT NULL,
  courier_id uuid,
  pickup_region_id uuid,
  pickup_city_id uuid,
  pickup_address text NOT NULL,
  destination_region_id uuid,
  destination_city_id uuid,
  destination_address text NOT NULL,
  parcel_description text NOT NULL,
  photo_path text,
  weight_grams integer,
  price_uzs integer,
  status order_status DEFAULT 'pending'::order_status NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted_at timestamp with time zone,
  deleted_by uuid,
  deletion_reason text,
  transport_mode text DEFAULT 'car'::text NOT NULL
);

CREATE TABLE public.profiles (
  id uuid NOT NULL,
  role app_role DEFAULT 'customer'::app_role NOT NULL,
  full_name text NOT NULL,
  phone text,
  preferred_language text DEFAULT 'uz'::text NOT NULL,
  city text,
  courier_review courier_review_status DEFAULT 'pending'::courier_review_status NOT NULL,
  is_available boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  courier_enabled boolean DEFAULT false NOT NULL
);

CREATE TABLE public.service_cities (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  region_id uuid NOT NULL,
  name_uz text NOT NULL,
  name_ru text NOT NULL,
  is_active boolean DEFAULT false NOT NULL
);

CREATE TABLE public.service_regions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name_uz text NOT NULL,
  name_ru text NOT NULL,
  code text,
  is_active boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.tariffs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  route_type text NOT NULL,
  base_price_uzs integer NOT NULL,
  included_weight_grams integer DEFAULT 1000 NOT NULL,
  extra_kg_price_uzs integer DEFAULT 0 NOT NULL,
  is_active boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.telegram_bot_sessions (
  telegram_chat_id bigint NOT NULL,
  user_id uuid NOT NULL,
  flow text NOT NULL,
  step text NOT NULL,
  payload jsonb DEFAULT '{}'::jsonb NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.telegram_chat_links (
  user_id uuid NOT NULL,
  telegram_chat_id bigint NOT NULL,
  linked_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.telegram_link_tokens (
  token_hash text NOT NULL,
  user_id uuid NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  consumed_at timestamp with time zone,
  attempts integer DEFAULT 0 NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.telegram_message_outbox (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  order_id uuid,
  telegram_chat_id bigint NOT NULL,
  event_type text NOT NULL,
  dedupe_key text NOT NULL,
  message_text text NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  attempts integer DEFAULT 0 NOT NULL,
  available_at timestamp with time zone DEFAULT now() NOT NULL,
  lease_until timestamp with time zone,
  sent_at timestamp with time zone,
  last_error text,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.telegram_processed_updates (
  update_id bigint NOT NULL,
  processed_at timestamp with time zone DEFAULT now() NOT NULL
);

-- PUBLIC CONSTRAINTS
ALTER TABLE public.admin_audit_logs ADD CONSTRAINT admin_audit_logs_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES auth.users(id);

ALTER TABLE public.admin_audit_logs ADD CONSTRAINT admin_audit_logs_pkey PRIMARY KEY (id);

ALTER TABLE public.admin_audit_logs ADD CONSTRAINT admin_audit_logs_target_user_id_fkey FOREIGN KEY (target_user_id) REFERENCES auth.users(id);

ALTER TABLE public.admin_memberships ADD CONSTRAINT admin_memberships_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);

ALTER TABLE public.admin_memberships ADD CONSTRAINT admin_memberships_pkey PRIMARY KEY (user_id);

ALTER TABLE public.admin_memberships ADD CONSTRAINT admin_memberships_staff_role_check CHECK (staff_role = ANY (ARRAY['super_admin'::text, 'admin'::text, 'operator'::text, 'supervisor'::text]));

ALTER TABLE public.admin_memberships ADD CONSTRAINT admin_memberships_super_admin_singleton CHECK (staff_role <> 'super_admin'::text OR is_active = true);

ALTER TABLE public.admin_memberships ADD CONSTRAINT admin_memberships_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.ai_agents ADD CONSTRAINT ai_agents_pkey PRIMARY KEY (agent_key);

ALTER TABLE public.ai_messages ADD CONSTRAINT ai_messages_from_agent_fkey FOREIGN KEY (from_agent) REFERENCES ai_agents(agent_key);

ALTER TABLE public.ai_messages ADD CONSTRAINT ai_messages_message_type_check CHECK (message_type = ANY (ARRAY['task'::text, 'question'::text, 'answer'::text, 'review'::text, 'notification'::text]));

ALTER TABLE public.ai_messages ADD CONSTRAINT ai_messages_pkey PRIMARY KEY (id);

ALTER TABLE public.ai_messages ADD CONSTRAINT ai_messages_task_id_fkey FOREIGN KEY (task_id) REFERENCES ai_tasks(id) ON DELETE CASCADE;

ALTER TABLE public.ai_messages ADD CONSTRAINT ai_messages_to_agent_fkey FOREIGN KEY (to_agent) REFERENCES ai_agents(agent_key);

ALTER TABLE public.ai_task_results ADD CONSTRAINT ai_task_results_agent_key_fkey FOREIGN KEY (agent_key) REFERENCES ai_agents(agent_key);

ALTER TABLE public.ai_task_results ADD CONSTRAINT ai_task_results_confidence_check CHECK (confidence >= 0::numeric AND confidence <= 1::numeric);

ALTER TABLE public.ai_task_results ADD CONSTRAINT ai_task_results_pkey PRIMARY KEY (id);

ALTER TABLE public.ai_task_results ADD CONSTRAINT ai_task_results_review_status_check CHECK (review_status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'needs_revision'::text]));

ALTER TABLE public.ai_task_results ADD CONSTRAINT ai_task_results_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES ai_agents(agent_key);

ALTER TABLE public.ai_task_results ADD CONSTRAINT ai_task_results_task_id_fkey FOREIGN KEY (task_id) REFERENCES ai_tasks(id) ON DELETE CASCADE;

ALTER TABLE public.ai_tasks ADD CONSTRAINT ai_tasks_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES ai_agents(agent_key);

ALTER TABLE public.ai_tasks ADD CONSTRAINT ai_tasks_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE public.ai_tasks ADD CONSTRAINT ai_tasks_pkey PRIMARY KEY (id);

ALTER TABLE public.ai_tasks ADD CONSTRAINT ai_tasks_priority_check CHECK (priority >= 1 AND priority <= 5);

ALTER TABLE public.ai_tasks ADD CONSTRAINT ai_tasks_requested_by_fkey FOREIGN KEY (requested_by) REFERENCES ai_agents(agent_key);

ALTER TABLE public.ai_tasks ADD CONSTRAINT ai_tasks_status_check CHECK (status = ANY (ARRAY['pending'::text, 'in_progress'::text, 'completed'::text, 'failed'::text, 'review_required'::text, 'cancelled'::text]));

ALTER TABLE public.delivery_codes ADD CONSTRAINT delivery_codes_attempts_check CHECK (attempts >= 0 AND attempts <= 10);

ALTER TABLE public.delivery_codes ADD CONSTRAINT delivery_codes_order_id_fkey FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;

ALTER TABLE public.delivery_codes ADD CONSTRAINT delivery_codes_pkey PRIMARY KEY (order_id);

ALTER TABLE public.notifications ADD CONSTRAINT notifications_order_id_fkey FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;

ALTER TABLE public.notifications ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);

ALTER TABLE public.notifications ADD CONSTRAINT notifications_recipient_id_fkey FOREIGN KEY (recipient_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public.notifications ADD CONSTRAINT notifications_recipient_id_order_id_notification_type_key UNIQUE (recipient_id, order_id, notification_type);

ALTER TABLE public.order_contacts ADD CONSTRAINT order_contacts_order_id_fkey FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;

ALTER TABLE public.order_contacts ADD CONSTRAINT order_contacts_pkey PRIMARY KEY (order_id);

ALTER TABLE public.order_events ADD CONSTRAINT order_events_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES profiles(id);

ALTER TABLE public.order_events ADD CONSTRAINT order_events_order_id_fkey FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;

ALTER TABLE public.order_events ADD CONSTRAINT order_events_pkey PRIMARY KEY (id);

ALTER TABLE public.orders ADD CONSTRAINT orders_assignment_consistency CHECK (status = 'pending'::order_status AND courier_id IS NULL OR (status = ANY (ARRAY['cancelled'::order_status, 'failed'::order_status])) OR (status <> ALL (ARRAY['pending'::order_status, 'cancelled'::order_status, 'failed'::order_status])) AND courier_id IS NOT NULL);

ALTER TABLE public.orders ADD CONSTRAINT orders_courier_id_fkey FOREIGN KEY (courier_id) REFERENCES profiles(id);

ALTER TABLE public.orders ADD CONSTRAINT orders_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id);

ALTER TABLE public.orders ADD CONSTRAINT orders_deleted_by_fkey FOREIGN KEY (deleted_by) REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE public.orders ADD CONSTRAINT orders_destination_city_id_fkey FOREIGN KEY (destination_city_id) REFERENCES service_cities(id);

ALTER TABLE public.orders ADD CONSTRAINT orders_destination_region_id_fkey FOREIGN KEY (destination_region_id) REFERENCES service_regions(id);

ALTER TABLE public.orders ADD CONSTRAINT orders_pickup_city_id_fkey FOREIGN KEY (pickup_city_id) REFERENCES service_cities(id);

ALTER TABLE public.orders ADD CONSTRAINT orders_pickup_region_id_fkey FOREIGN KEY (pickup_region_id) REFERENCES service_regions(id);

ALTER TABLE public.orders ADD CONSTRAINT orders_pkey PRIMARY KEY (id);

ALTER TABLE public.orders ADD CONSTRAINT orders_price_uzs_check CHECK (price_uzs IS NULL OR price_uzs >= 0);

ALTER TABLE public.orders ADD CONSTRAINT orders_tracking_code_key UNIQUE (tracking_code);

ALTER TABLE public.orders ADD CONSTRAINT orders_transport_mode_check CHECK (transport_mode = ANY (ARRAY['car'::text, 'scooter'::text, 'foot'::text]));

ALTER TABLE public.orders ADD CONSTRAINT orders_weight_grams_check CHECK (weight_grams IS NULL OR weight_grams > 0);

ALTER TABLE public.profiles ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.profiles ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);

ALTER TABLE public.profiles ADD CONSTRAINT profiles_preferred_language_check CHECK (preferred_language = ANY (ARRAY['uz'::text, 'ru'::text]));

ALTER TABLE public.service_cities ADD CONSTRAINT service_cities_pkey PRIMARY KEY (id);

ALTER TABLE public.service_cities ADD CONSTRAINT service_cities_region_id_fkey FOREIGN KEY (region_id) REFERENCES service_regions(id) ON DELETE CASCADE;

ALTER TABLE public.service_cities ADD CONSTRAINT service_cities_region_id_name_uz_key UNIQUE (region_id, name_uz);

ALTER TABLE public.service_regions ADD CONSTRAINT service_regions_code_key UNIQUE (code);

ALTER TABLE public.service_regions ADD CONSTRAINT service_regions_pkey PRIMARY KEY (id);

ALTER TABLE public.tariffs ADD CONSTRAINT tariffs_base_price_uzs_check CHECK (base_price_uzs >= 0);

ALTER TABLE public.tariffs ADD CONSTRAINT tariffs_extra_kg_price_uzs_check CHECK (extra_kg_price_uzs >= 0);

ALTER TABLE public.tariffs ADD CONSTRAINT tariffs_included_weight_grams_check CHECK (included_weight_grams > 0);

ALTER TABLE public.tariffs ADD CONSTRAINT tariffs_pkey PRIMARY KEY (id);

ALTER TABLE public.tariffs ADD CONSTRAINT tariffs_route_type_check CHECK (route_type = ANY (ARRAY['intra_city'::text, 'inter_city'::text]));

ALTER TABLE public.telegram_bot_sessions ADD CONSTRAINT telegram_bot_sessions_flow_check CHECK (flow = 'customer_order'::text);

ALTER TABLE public.telegram_bot_sessions ADD CONSTRAINT telegram_bot_sessions_pkey PRIMARY KEY (telegram_chat_id);

ALTER TABLE public.telegram_bot_sessions ADD CONSTRAINT telegram_bot_sessions_telegram_chat_id_check CHECK (telegram_chat_id > 0);

ALTER TABLE public.telegram_bot_sessions ADD CONSTRAINT telegram_bot_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.telegram_chat_links ADD CONSTRAINT telegram_chat_links_pkey PRIMARY KEY (user_id);

ALTER TABLE public.telegram_chat_links ADD CONSTRAINT telegram_chat_links_telegram_chat_id_key UNIQUE (telegram_chat_id);

ALTER TABLE public.telegram_chat_links ADD CONSTRAINT telegram_chat_links_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.telegram_link_tokens ADD CONSTRAINT telegram_link_tokens_attempts_check CHECK (attempts >= 0 AND attempts <= 5);

ALTER TABLE public.telegram_link_tokens ADD CONSTRAINT telegram_link_tokens_pkey PRIMARY KEY (token_hash);

ALTER TABLE public.telegram_link_tokens ADD CONSTRAINT telegram_link_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.telegram_message_outbox ADD CONSTRAINT telegram_message_outbox_attempts_check CHECK (attempts >= 0);

ALTER TABLE public.telegram_message_outbox ADD CONSTRAINT telegram_message_outbox_dedupe_key_key UNIQUE (dedupe_key);

ALTER TABLE public.telegram_message_outbox ADD CONSTRAINT telegram_message_outbox_order_id_fkey FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;

ALTER TABLE public.telegram_message_outbox ADD CONSTRAINT telegram_message_outbox_pkey PRIMARY KEY (id);

ALTER TABLE public.telegram_message_outbox ADD CONSTRAINT telegram_message_outbox_status_check CHECK (status = ANY (ARRAY['pending'::text, 'processing'::text, 'sent'::text, 'dead'::text]));

ALTER TABLE public.telegram_message_outbox ADD CONSTRAINT telegram_message_outbox_telegram_chat_id_check CHECK (telegram_chat_id > 0);

ALTER TABLE public.telegram_processed_updates ADD CONSTRAINT telegram_processed_updates_pkey PRIMARY KEY (update_id);

-- PUBLIC SECONDARY INDEXES
CREATE INDEX admin_audit_logs_actor_created_idx ON public.admin_audit_logs USING btree (actor_id, created_at DESC);

CREATE INDEX admin_audit_logs_created_at_idx ON public.admin_audit_logs USING btree (created_at DESC);

CREATE INDEX admin_audit_logs_target_user_id_idx ON public.admin_audit_logs USING btree (target_user_id);

CREATE INDEX admin_memberships_active_role_idx ON public.admin_memberships USING btree (is_active, staff_role);

CREATE INDEX admin_memberships_created_by_idx ON public.admin_memberships USING btree (created_by);

CREATE UNIQUE INDEX admin_memberships_single_active_super_admin_idx ON public.admin_memberships USING btree (staff_role) WHERE ((staff_role = 'super_admin'::text) AND (is_active = true));

CREATE INDEX ai_messages_task_created_idx ON public.ai_messages USING btree (task_id, created_at);

CREATE INDEX ai_messages_to_read_idx ON public.ai_messages USING btree (to_agent, read_at, created_at);

CREATE INDEX ai_task_results_task_created_idx ON public.ai_task_results USING btree (task_id, created_at DESC);

CREATE INDEX ai_tasks_assigned_status_idx ON public.ai_tasks USING btree (assigned_to, status, created_at DESC);

CREATE INDEX ai_tasks_status_created_idx ON public.ai_tasks USING btree (status, created_at DESC);

CREATE INDEX notifications_order_id_idx ON public.notifications USING btree (order_id);

CREATE INDEX notifications_recipient_created_idx ON public.notifications USING btree (recipient_id, created_at DESC);

CREATE INDEX order_events_actor_id_idx ON public.order_events USING btree (actor_id);

CREATE INDEX order_events_order_idx ON public.order_events USING btree (order_id, created_at);

CREATE INDEX orders_courier_created_idx ON public.orders USING btree (courier_id, created_at DESC);

CREATE INDEX orders_customer_created_idx ON public.orders USING btree (customer_id, created_at DESC);

CREATE INDEX orders_destination_city_id_idx ON public.orders USING btree (destination_city_id);

CREATE INDEX orders_destination_region_id_idx ON public.orders USING btree (destination_region_id);

CREATE INDEX orders_not_deleted_created_idx ON public.orders USING btree (created_at DESC) WHERE (deleted_at IS NULL);

CREATE INDEX orders_pickup_city_id_idx ON public.orders USING btree (pickup_city_id);

CREATE INDEX orders_pickup_region_id_idx ON public.orders USING btree (pickup_region_id);

CREATE INDEX orders_status_created_idx ON public.orders USING btree (status, created_at DESC);

CREATE INDEX telegram_message_outbox_ready_idx ON public.telegram_message_outbox USING btree (status, available_at, id) WHERE (status = ANY (ARRAY['pending'::text, 'processing'::text]));

-- PUBLIC FUNCTIONS (42 definitions)
CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_order_id uuid;
  v_courier_id uuid;
  v_customer_id uuid;
  v_status public.order_status;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT public.is_approved_available_courier() THEN
    RAISE EXCEPTION 'Courier must be approved and available to accept orders';
  END IF;
  UPDATE public.orders
     SET courier_id = auth.uid(), status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   WHERE id = p_order_id
     AND status = 'pending'::public.order_status
     AND courier_id IS NULL
  RETURNING id, courier_id, customer_id, status
       INTO v_order_id, v_courier_id, v_customer_id, v_status;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('success', false, 'message', 'Order is no longer available');
  END IF;
  INSERT INTO public.order_events(order_id, actor_id, status, note)
  VALUES (v_order_id, auth.uid(), v_status, 'Buyurtma kuryer tomonidan qabul qilindi');
  INSERT INTO public.notifications(recipient_id, order_id, notification_type, title, body)
  VALUES (v_customer_id, v_order_id, 'order_status', 'Kuryer biriktirildi',
          'Buyurtmangizni kuryer qabul qildi va yetkazishga tayyorlanmoqda.');
  RETURN pg_catalog.jsonb_build_object('success', true, 'order_id', v_order_id,
    'courier_id', v_courier_id, 'status', v_status);
END;
$function$


CREATE OR REPLACE FUNCTION public.admin_dashboard_summary()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_summary jsonb;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin','operator','supervisor']::text[]) then
    raise exception 'Administrator access required';
  end if;

  select pg_catalog.jsonb_build_object(
    'total_couriers', (select count(*) from public.profiles p where p.role='courier'::public.app_role or p.courier_enabled=true),
    'available_couriers', (select count(*) from public.profiles p where (p.role='courier'::public.app_role or p.courier_enabled=true) and p.is_available=true),
    'pending_couriers', (select count(*) from public.profiles p where (p.role='courier'::public.app_role or p.courier_enabled=true) and p.courier_review='pending'::public.courier_review_status),
    'total_orders', (select count(*) from public.orders),
    'new_orders', (select count(*) from public.orders o where o.status='pending'::public.order_status),
    'active_orders', (select count(*) from public.orders o where o.status not in ('completed'::public.order_status,'cancelled'::public.order_status,'failed'::public.order_status)),
    'completed_orders', (select count(*) from public.orders o where o.status='completed'::public.order_status)
  ) into v_summary;

  return v_summary;
end;
$function$


CREATE OR REPLACE FUNCTION public.admin_manage_order(p_order_id uuid, p_action text, p_courier_id uuid DEFAULT NULL::uuid, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
  v_previous_courier uuid;
  v_next_status public.order_status;
  v_note text;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin','operator']::text[]) then
    raise exception 'Bu amal uchun vakolat yetarli emas.';
  end if;

  if p_action is null or p_action not in ('assign','cancel','fail') then
    raise exception 'Buyurtma amali noto‘g‘ri.';
  end if;

  if p_action in ('cancel','fail')
     and not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Operator buyurtmani faqat kuryerga biriktirishi mumkin.';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found then
    raise exception 'Buyurtma topilmadi.';
  end if;

  v_previous_courier := v_order.courier_id;
  v_note := left(coalesce(nullif(trim(p_note),''),'Administrator action'),300);

  if p_action = 'assign' then
    if p_courier_id is null then
      raise exception 'Kuryer tanlanishi shart.';
    end if;
    if v_order.status not in ('pending'::public.order_status,'assigned'::public.order_status) then
      raise exception 'Kuryer faqat olib ketishdan oldin biriktiriladi.';
    end if;
    if not exists (
      select 1 from public.profiles p
      where p.id = p_courier_id
        and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
        and p.courier_review = 'approved'::public.courier_review_status
    ) then
      raise exception 'Faqat administrator tasdiqlagan kuryerga buyurtma biriktirish mumkin.';
    end if;

    update public.orders
       set courier_id = p_courier_id,
           status = 'assigned'::public.order_status,
           updated_at = pg_catalog.now()
     where id = p_order_id;

    insert into public.order_events(order_id,actor_id,status,note)
    values (p_order_id,(select auth.uid()),'assigned'::public.order_status,v_note);

    if v_previous_courier is distinct from p_courier_id then
      insert into public.notifications(recipient_id,order_id,notification_type,title,body)
      values (p_courier_id,p_order_id,'order_assigned','Buyurtma biriktirildi','Administrator Sizga buyurtma biriktirdi.');
      if v_previous_courier is not null then
        insert into public.notifications(recipient_id,order_id,notification_type,title,body)
        values (v_previous_courier,p_order_id,'order_reassigned','Buyurtma boshqa kuryerga berildi','Buyurtma boshqa kuryerga biriktirildi.');
      end if;
    end if;

    insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
    values ((select auth.uid()),'order_assign',p_courier_id,
      pg_catalog.jsonb_build_object('order_id',p_order_id,'previous_courier_id',v_previous_courier,'note',v_note));

    return pg_catalog.jsonb_build_object('success',true,'status','assigned','courier_id',p_courier_id);
  end if;

  if v_order.status in ('completed'::public.order_status,'cancelled'::public.order_status,'failed'::public.order_status) then
    raise exception 'Yakunlangan buyurtma holatini o‘zgartirib bo‘lmaydi.';
  end if;

  if p_action = 'cancel' then
    v_next_status := 'cancelled'::public.order_status;
  else
    v_next_status := 'failed'::public.order_status;
  end if;

  update public.orders set status=v_next_status,updated_at=pg_catalog.now() where id=p_order_id;
  insert into public.order_events(order_id,actor_id,status,note)
  values (p_order_id,(select auth.uid()),v_next_status,v_note);

  insert into public.notifications(recipient_id,order_id,notification_type,title,body)
  values (v_order.customer_id,p_order_id,'order_status','Buyurtma holati yangilandi',
    case when p_action='cancel' then 'Buyurtma administrator tomonidan bekor qilindi.' else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end);

  if v_previous_courier is not null then
    insert into public.notifications(recipient_id,order_id,notification_type,title,body)
    values (v_previous_courier,p_order_id,'order_status','Buyurtma holati yangilandi',
      case when p_action='cancel' then 'Buyurtma administrator tomonidan bekor qilindi.' else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end);
  end if;

  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values ((select auth.uid()),'order_'||p_action,v_order.customer_id,
    pg_catalog.jsonb_build_object('order_id',p_order_id,'previous_status',v_order.status,'new_status',v_next_status,'courier_id',v_previous_courier,'note',v_note));

  return pg_catalog.jsonb_build_object('success',true,'status',v_next_status);
end;
$function$


CREATE OR REPLACE FUNCTION public.admin_set_courier_availability(p_profile_id uuid, p_available boolean, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_review public.courier_review_status;
  v_previous boolean;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Faqat Administrator yoki Super Admin kuryer faolligini boshqarishi mumkin.';
  end if;
  if p_profile_id is null or p_available is null then
    raise exception 'Kuryer va faollik holati ko‘rsatilishi shart.';
  end if;

  select courier_review, is_available into v_review, v_previous
  from public.profiles
  where id=p_profile_id and (role='courier'::public.app_role or courier_enabled=true)
  for update;

  if not found then raise exception 'Kuryer profili topilmadi.'; end if;
  if p_available=true and v_review is distinct from 'approved'::public.courier_review_status then
    raise exception 'Faqat administrator tasdiqlagan kuryerni faollashtirish mumkin.';
  end if;

  update public.profiles set is_available=p_available, updated_at=pg_catalog.now()
  where id=p_profile_id;

  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values((select auth.uid()),'courier_availability',p_profile_id,
    pg_catalog.jsonb_build_object('previous_available',v_previous,'new_available',p_available,'review',v_review,'note',left(coalesce(p_note,''),300)));

  return pg_catalog.jsonb_build_object('success',true,'is_available',p_available);
end;
$function$


CREATE OR REPLACE FUNCTION public.admin_set_courier_review(p_profile_id uuid, p_review courier_review_status)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_previous_review public.courier_review_status;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Kuryerni tekshirish uchun Administrator yoki Super Admin vakolati kerak.';
  end if;

  if p_profile_id is null or p_review is null
     or p_review not in ('pending'::public.courier_review_status,
                         'approved'::public.courier_review_status,
                         'rejected'::public.courier_review_status) then
    raise exception 'Kuryer tekshiruvi holati noto‘g‘ri.';
  end if;

  select courier_review into v_previous_review
  from public.profiles
  where id = p_profile_id
    and (role = 'courier'::public.app_role or courier_enabled = true)
  for update;

  if not found then raise exception 'Kuryer profili topilmadi.'; end if;

  update public.profiles
  set courier_review = p_review,
      is_available = case when p_review = 'rejected'::public.courier_review_status then false else is_available end,
      updated_at = pg_catalog.now()
  where id = p_profile_id;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values ((select auth.uid()), 'courier_review', p_profile_id,
    pg_catalog.jsonb_build_object('previous_review', v_previous_review, 'new_review', p_review));

  return pg_catalog.jsonb_build_object('success', true, 'review', p_review);
end;
$function$


CREATE OR REPLACE FUNCTION public.advance_delivery_status(p_order_id uuid, p_next_status order_status)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
  v_effective_status public.order_status := p_next_status;
  v_note text;
  v_notification text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer buyurtma holatini yangilashi mumkin.';
  end if;

  if p_next_status is null or p_next_status not in (
    'picked_up'::public.order_status,
    'in_transit'::public.order_status,
    'completed'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;

  -- Backward compatibility: older app builds request awaiting_confirmation
  -- as the "delivered" action. In temporary no-code mode, complete directly.
  if p_next_status = 'awaiting_confirmation'::public.order_status then
    v_effective_status := 'completed'::public.order_status;
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then raise exception 'Order not found'; end if;
  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can update this order';
  end if;

  if not (
    (v_order.status = 'assigned'::public.order_status and v_effective_status = 'picked_up'::public.order_status)
    or (v_order.status = 'picked_up'::public.order_status and v_effective_status = 'in_transit'::public.order_status)
    or (v_order.status = 'in_transit'::public.order_status and v_effective_status = 'completed'::public.order_status)
    or (v_order.status = 'awaiting_confirmation'::public.order_status and v_effective_status = 'completed'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  if v_effective_status = 'completed'::public.order_status then
    v_note := 'Buyurtma kuryer tomonidan tasdiqlash kodisiz yakunlandi (vaqtinchalik tartib).';
    v_notification := 'Buyurtmangiz kuryer tomonidan yetkazilgan deb belgilandi.';
  elsif v_effective_status = 'picked_up'::public.order_status then
    v_note := 'Kuryer jo‘natmani olib ketdi';
    v_notification := 'Kuryer jo‘natmangizni olib ketdi.';
  else
    v_note := 'Jo‘natma manzilga qarab yo‘lda';
    v_notification := 'Jo‘natmangiz manzilga qarab yo‘lda.';
  end if;

  update public.orders
     set status = v_effective_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), v_effective_status, v_note);

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    case when v_effective_status = 'completed'::public.order_status
      then 'Buyurtma yetkazildi' else 'Buyurtma holati yangilandi' end,
    v_notification
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', v_effective_status);
end;
$function$


CREATE OR REPLACE FUNCTION public.audit_admin_catalog_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_old jsonb;
  v_new jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'Authenticated actor required for catalog changes.';
  end if;

  if tg_op in ('UPDATE','DELETE') then v_old := pg_catalog.to_jsonb(old); end if;
  if tg_op in ('INSERT','UPDATE') then v_new := pg_catalog.to_jsonb(new); end if;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()),
    'catalog_' || tg_table_name || '_' || lower(tg_op),
    null,
    pg_catalog.jsonb_build_object('old', v_old, 'new', v_new)
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$


CREATE OR REPLACE FUNCTION public.claim_telegram_outbox(p_limit integer DEFAULT 20)
 RETURNS TABLE(id bigint, telegram_chat_id bigint, message_text text, attempts integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 return query with picked as (
  select o.id from public.telegram_message_outbox o where ((o.status='pending' and o.available_at<=now()) or (o.status='processing' and o.lease_until<now()))
  order by o.id for update skip locked limit greatest(1,least(coalesce(p_limit,20),100)))
 update public.telegram_message_outbox o set status='processing',lease_until=now()+interval '2 minutes' from picked where o.id=picked.id
 returning o.id,o.telegram_chat_id,o.message_text,o.attempts;
end; $function$


CREATE OR REPLACE FUNCTION public.claim_telegram_update(p_update_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if coalesce(auth.role(), '') <> 'service_role' then raise exception 'service role required' using errcode = '42501'; end if;
 if p_update_id is null or p_update_id <= 0 then return false; end if;
 insert into public.telegram_processed_updates(update_id) values (p_update_id) on conflict (update_id) do nothing;
 return found;
end; $function$


CREATE OR REPLACE FUNCTION public.complete_telegram_outbox(p_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 update public.telegram_message_outbox set status='sent',sent_at=now(),lease_until=null,last_error=null where id=p_id and status='processing';
 return found;
end; $function$


CREATE OR REPLACE FUNCTION public.confirm_delivery_code(p_order_id uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
  v_code public.delivery_codes%rowtype;
  v_normalized text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer tasdiqlash kodini kiritishi mumkin.';
  end if;

  v_normalized := upper(trim(coalesce(p_code, '')));
  if v_normalized !~ '^[0-9]{4}$' then
    return pg_catalog.jsonb_build_object('success', false, 'message', '4 xonali kod noto‘g‘ri');
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can confirm delivery';
  end if;

  if v_order.status <> 'awaiting_confirmation'::public.order_status then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  end if;

  select * into v_code
    from public.delivery_codes
   where order_id = p_order_id
   for update;

  if not found or v_code.consumed_at is not null
     or v_code.expires_at <= pg_catalog.now() or v_code.attempts >= 5 then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
  end if;

  update public.delivery_codes
     set attempts = attempts + 1
   where order_id = p_order_id;

  if v_code.code_hash <> encode(extensions.digest(v_normalized, 'sha256'), 'hex') then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  end if;

  update public.delivery_codes
     set consumed_at = pg_catalog.now()
   where order_id = p_order_id;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), 'completed'::public.order_status, 'Yetkazib berish qabul qiluvchi kodi bilan tasdiqlandi');

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status',
    'Buyurtma yetkazildi',
    'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma yakunlandi.'
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', 'completed');
end;
$function$


CREATE OR REPLACE FUNCTION public.consume_telegram_link_token(p_token_hash text, p_chat_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_token public.telegram_link_tokens%rowtype; v_existing_user uuid;
begin
 if coalesce(auth.role(), '') <> 'service_role' then raise exception 'service role required' using errcode = '42501'; end if;
 if p_token_hash is null or length(p_token_hash) <> 64 or p_chat_id is null or p_chat_id <= 0 then return false; end if;
 select * into v_token from public.telegram_link_tokens where token_hash = p_token_hash for update;
 if not found or v_token.consumed_at is not null or v_token.expires_at <= now() or v_token.attempts >= 5 then return false; end if;
 select user_id into v_existing_user from public.telegram_chat_links where telegram_chat_id = p_chat_id;
 if v_existing_user is not null and v_existing_user <> v_token.user_id then
  update public.telegram_link_tokens set attempts = attempts + 1 where token_hash = p_token_hash; return false;
 end if;
 insert into public.telegram_chat_links(user_id, telegram_chat_id, linked_at) values (v_token.user_id, p_chat_id, now())
 on conflict (user_id) do update set telegram_chat_id = excluded.telegram_chat_id, linked_at = now();
 update public.telegram_link_tokens set consumed_at = now() where token_hash = p_token_hash;
 delete from public.telegram_link_tokens where user_id = v_token.user_id and token_hash <> p_token_hash;
 return true;
exception when unique_violation then return false;
end; $function$


CREATE OR REPLACE FUNCTION public.create_order(p_pickup_address text, p_destination_address text, p_parcel_description text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text, p_weight_grams integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_order_id uuid;
  v_tracking_code text;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid) then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;
  if public.is_admin() then
    raise exception 'Administrator akkaunti orqali mijoz buyurtmasi yaratib bo‘lmaydi';
  end if;
  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description, ''))) not between 2 and 500
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name, ''))) not between 2 and 100
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name, ''))) not between 2 and 100
     or pg_catalog.length(v_sender_digits) not between 9 and 15
     or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
    raise exception 'Buyurtma ma’lumotlarini tekshiring: manzil, ism va telefon raqamlari to‘liq bo‘lishi kerak';
  end if;
  if p_weight_grams is not null and (p_weight_grams < 1 or p_weight_grams > 100000) then
    raise exception 'Jo‘natma og‘irligi 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;
  insert into public.orders (customer_id, pickup_address, destination_address, parcel_description, weight_grams)
  values (v_uid, pg_catalog.btrim(p_pickup_address), pg_catalog.btrim(p_destination_address),
          pg_catalog.btrim(p_parcel_description), p_weight_grams)
  returning id, tracking_code into v_order_id, v_tracking_code;
  insert into public.order_contacts (order_id, sender_name, sender_phone, recipient_name, recipient_phone)
  values (v_order_id, pg_catalog.btrim(p_sender_name), pg_catalog.btrim(p_sender_phone),
          pg_catalog.btrim(p_recipient_name), pg_catalog.btrim(p_recipient_phone));
  return pg_catalog.jsonb_build_object(
    'success', true, 'order_id', v_order_id, 'tracking_code', v_tracking_code
  );
end;
$function$


CREATE OR REPLACE FUNCTION public.customer_cancel_order(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.customer_id is distinct from auth.uid() then
    raise exception 'Only the customer who created the order can cancel it';
  end if;
  if v_order.status not in ('pending'::public.order_status, 'assigned'::public.order_status) then
    raise exception 'Order can only be cancelled before courier pickup';
  end if;
  update public.orders
     set status = 'cancelled'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;
  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, auth.uid(), 'cancelled'::public.order_status,
          'Buyurtma mijoz tomonidan bekor qilindi');
  if v_order.courier_id is not null then
    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (v_order.courier_id, p_order_id, 'order_status',
            'Buyurtma bekor qilindi',
            'Mijoz buyurtmani kuryer jo‘natmani olib ketishidan oldin bekor qildi.');
  end if;
  return pg_catalog.jsonb_build_object('success', true, 'status', 'cancelled');
end;
$function$


CREATE OR REPLACE FUNCTION public.disable_cities_when_region_disabled()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if old.is_active = true and new.is_active = false then
    update public.service_cities
    set is_active = false
    where region_id = new.id and is_active = true;
  end if;
  return new;
end;
$function$


CREATE OR REPLACE FUNCTION public.enqueue_order_telegram_events()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET row_security TO 'off'
AS $function$
declare v_chat bigint; v_status text:=new.status::text; v_tracking text:=coalesce(new.tracking_code,new.id::text);
begin
 if tg_op='INSERT' then
  select l.telegram_chat_id into v_chat from public.telegram_chat_links l where l.user_id=new.customer_id;
  if v_chat is not null then perform public.enqueue_telegram_message(new.id,v_chat,'customer_order_created',new.id::text||':'||v_chat::text||':customer_order_created',
   'Nazar Express: buyurtmangiz qabul qilindi. Trek-kod: '||v_tracking||E'\nHolat: '||v_status||E'\nBuyurtmalar: /orders'); end if;
  for v_chat in select l.telegram_chat_id from public.telegram_chat_links l join public.profiles p on p.id=l.user_id
   where (p.role='courier'::public.app_role or p.courier_enabled=true) and p.courier_review='approved'::public.courier_review_status and p.is_available=true
  loop perform public.enqueue_telegram_message(new.id,v_chat,'courier_new_order',new.id::text||':'||v_chat::text||':courier_new_order',
   'Yangi yuk mavjud! #'||v_tracking||E'\n'||coalesce(new.pickup_address,'Manzil kiritilmagan')||' → '||coalesce(new.destination_address,'Manzil kiritilmagan')
   ||E'\nOg‘irlik: '||coalesce((new.weight_grams::numeric/1000)::text||' kg','—')||E'\nBuyurtmani botdagi /open bo‘limidan ko‘ring.'); end loop;
  return new;
 end if;
 if new.status is distinct from old.status or new.courier_id is distinct from old.courier_id then
  if new.customer_id is not null then select l.telegram_chat_id into v_chat from public.telegram_chat_links l where l.user_id=new.customer_id;
   if v_chat is not null then perform public.enqueue_telegram_message(new.id,v_chat,'customer_order_status',new.id::text||':'||v_chat::text||':customer_status:'||v_status,
    'Nazar Express: buyurtma #'||v_tracking||E'\nYangi holat: '||v_status||E'\nBuyurtmalar: /orders'); end if; end if;
  if new.courier_id is not null then select l.telegram_chat_id into v_chat from public.telegram_chat_links l where l.user_id=new.courier_id;
   if v_chat is not null then perform public.enqueue_telegram_message(new.id,v_chat,'courier_order_status',new.id::text||':'||v_chat::text||':courier_status:'||v_status,
    'Nazar Express: sizga biriktirilgan buyurtma #'||v_tracking||E'\nYangi holat: '||v_status); end if; end if;
 end if; return new;
end; $function$


CREATE OR REPLACE FUNCTION public.enqueue_telegram_message(p_order_id uuid, p_chat_id bigint, p_event_type text, p_dedupe_key text, p_message_text text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if p_chat_id is null or p_chat_id<=0 or p_message_text is null or pg_catalog.length(p_message_text)=0 then return; end if;
 insert into public.telegram_message_outbox(order_id,telegram_chat_id,event_type,dedupe_key,message_text)
 values(p_order_id,p_chat_id,p_event_type,p_dedupe_key,p_message_text) on conflict(dedupe_key) do nothing;
end; $function$


CREATE OR REPLACE FUNCTION public.fail_telegram_outbox(p_id bigint, p_error text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_attempts integer;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 update public.telegram_message_outbox set attempts=attempts+1,status=case when attempts+1>=8 then 'dead' else 'pending' end,
 available_at=now()+make_interval(secs=>least(3600,(30*power(2,least(attempts,7)))::integer)),lease_until=null,
 last_error=left(coalesce(p_error,'Telegram delivery failed'),500) where id=p_id and status='processing' returning attempts into v_attempts;
 return found;
end; $function$


CREATE OR REPLACE FUNCTION public.get_my_admin_membership()
 RETURNS TABLE(staff_role text, is_active boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select m.staff_role, m.is_active
  from public.admin_memberships m
  where m.user_id = (select auth.uid())
  limit 1;
$function$


CREATE OR REPLACE FUNCTION public.get_telegram_runtime_secret(p_name text)
 RETURNS text
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select decrypted_secret
 from vault.decrypted_secrets
 where name = p_name
   and p_name in ('telegram_webhook_secret','telegram_worker_secret')
 limit 1
$function$


CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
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
$function$


CREATE OR REPLACE FUNCTION public.has_staff_role(p_allowed_roles text[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.admin_memberships m
    where m.user_id = (select auth.uid())
      and m.is_active = true
      and m.staff_role = any(coalesce(p_allowed_roles, array[]::text[]))
  );
$function$


CREATE OR REPLACE FUNCTION public.is_active_courier()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET row_security TO 'off'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND (p.role = 'courier'::public.app_role OR p.courier_enabled = true)
      AND p.is_available = true
  );
$function$


CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select public.has_staff_role(array['super_admin','admin','operator','supervisor']::text[]);
$function$


CREATE OR REPLACE FUNCTION public.is_approved_available_courier()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET row_security TO 'off'
AS $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
      and p.is_available = true
  );
$function$


CREATE OR REPLACE FUNCTION public.is_super_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET row_security TO 'off'
AS $function$
  select exists (
    select 1
    from public.admin_memberships m
    where m.user_id = (select auth.uid())
      and m.staff_role = 'super_admin'
      and m.is_active = true
  );
$function$


CREATE OR REPLACE FUNCTION public.notify_active_couriers_new_order()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET row_security TO 'off'
AS $function$
BEGIN
  INSERT INTO public.notifications (recipient_id, order_id, notification_type, title, body)
  SELECT p.id, NEW.id, 'new_order', 'Yangi buyurtma',
         'Yangi yetkazib berish buyurtmasi mavjud.'
  FROM public.profiles p
  WHERE p.role = 'courier'::public.app_role OR p.courier_enabled = true
  ON CONFLICT (recipient_id, order_id, notification_type) DO NOTHING;
  RETURN NEW;
END;
$function$


CREATE OR REPLACE FUNCTION public.register_as_courier(p_full_name text, p_phone text, p_city text)
 RETURNS jsonb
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
$function$


CREATE OR REPLACE FUNCTION public.release_telegram_update(p_update_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_count integer;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_update_id is null or p_update_id <= 0 then
    return false;
  end if;
  delete from public.telegram_processed_updates where update_id = p_update_id;
  get diagnostics v_count = row_count;
  return v_count > 0;
end;
$function$


CREATE OR REPLACE FUNCTION public.request_delivery_confirmation(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_order public.orders%rowtype;
  v_code text;
  v_bytes bytea;
  v_number bigint;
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
    RAISE EXCEPTION 'Tasdiqlash kodi faqat buyurtma yo‘lda bo‘lganda so‘raladi.';
  END IF;

  v_bytes := extensions.gen_random_bytes(4);
  v_number :=
      (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes, 3)::bigint;
  v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

  DELETE FROM public.delivery_codes WHERE order_id = p_order_id;
  INSERT INTO public.delivery_codes(order_id, code_hash, expires_at, attempts)
  VALUES (
    p_order_id,
    encode(extensions.digest(v_code, 'sha256'), 'hex'),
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

  RETURN jsonb_build_object('success', true, 'status', 'awaiting_confirmation');
END;
$function$


CREATE OR REPLACE FUNCTION public.set_courier_availability(p_available boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF p_available IS NULL THEN RAISE EXCEPTION 'Availability value is required'; END IF;
  UPDATE public.profiles
     SET is_available = p_available, updated_at = pg_catalog.now()
   WHERE id = v_uid
     AND (role = 'courier'::public.app_role OR courier_enabled = true);
  IF NOT FOUND THEN RAISE EXCEPTION 'Avval kuryer sifatida ro‘yxatdan o‘ting'; END IF;
  RETURN pg_catalog.jsonb_build_object('success', true, 'is_available', p_available);
END;
$function$


CREATE OR REPLACE FUNCTION public.super_admin_delete_order(p_order_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
  v_reason text;
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'Buyurtma tarixini o‘chirish faqat Super Admin uchun ruxsat etilgan.';
  end if;
  if p_order_id is null then
    raise exception 'Buyurtma ID ko‘rsatilishi shart.';
  end if;
  v_reason := left(nullif(trim(coalesce(p_reason,'')),''),300);
  select * into v_order from public.orders
  where id = p_order_id and deleted_at is null for update;
  if not found then
    raise exception 'Buyurtma topilmadi yoki avval o‘chirilgan.';
  end if;
  update public.orders
  set deleted_at = pg_catalog.now(),
      deleted_by = (select auth.uid()),
      deletion_reason = v_reason,
      updated_at = pg_catalog.now()
  where id = p_order_id;
  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()), 'order_history_soft_delete', v_order.customer_id,
    pg_catalog.jsonb_build_object(
      'order_id', v_order.id,
      'tracking_code', v_order.tracking_code,
      'previous_status', v_order.status,
      'reason', v_reason,
      'deleted_at', pg_catalog.now()
    )
  );
  return pg_catalog.jsonb_build_object('success', true, 'deleted', true);
end;
$function$


CREATE OR REPLACE FUNCTION public.super_admin_list_deleted_orders()
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'O‘chirilgan buyurtmalarni faqat Super Admin ko‘ra oladi.';
  end if;
  return query
    select pg_catalog.jsonb_build_object(
      'id', o.id,
      'tracking_code', o.tracking_code,
      'status', o.status,
      'deleted_at', o.deleted_at,
      'deletion_reason', o.deletion_reason,
      'created_at', o.created_at
    )
    from public.orders o
    where o.deleted_at is not null
    order by o.deleted_at desc
    limit 500;
end;
$function$


CREATE OR REPLACE FUNCTION public.super_admin_manage_staff(p_user_id uuid, p_staff_role text, p_is_active boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_old_role text;
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'Faqat Super Admin bu amalni bajarishi mumkin.';
  end if;
  if p_user_id is null or p_user_id = (select auth.uid()) then
    raise exception 'O‘z akkauntingizni bu funksiya orqali o‘zgartira olmaysiz.';
  end if;
  if p_staff_role not in ('admin','operator','supervisor') then
    raise exception 'Lavozim noto‘g‘ri.';
  end if;
  if p_is_active is null then
    raise exception 'Faollik holati ko‘rsatilishi kerak.';
  end if;
  if not exists (select 1 from public.profiles p where p.id = p_user_id) then
    raise exception 'Foydalanuvchi profili topilmadi.';
  end if;

  select m.staff_role into v_old_role
  from public.admin_memberships m where m.user_id = p_user_id
  for update;

  if v_old_role = 'super_admin' then
    raise exception 'Super Admin akkauntini o‘zgartirish mumkin emas.';
  end if;

  insert into public.admin_memberships(user_id, staff_role, is_active, created_by, updated_at)
  values (p_user_id, p_staff_role, p_is_active, (select auth.uid()), now())
  on conflict (user_id) do update
    set staff_role = excluded.staff_role,
        is_active = excluded.is_active,
        updated_at = now();

  update public.profiles
  set role = case when p_is_active then 'admin' else 'customer' end
  where id = p_user_id;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values ((select auth.uid()), 'staff_upsert', p_user_id,
          jsonb_build_object('role', p_staff_role, 'active', p_is_active, 'previous_role', v_old_role));

  return jsonb_build_object('success', true, 'staff_role', p_staff_role, 'is_active', p_is_active);
end;
$function$


CREATE OR REPLACE FUNCTION public.super_admin_restore_order(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'Buyurtmani tiklash faqat Super Admin uchun ruxsat etilgan.';
  end if;
  select * into v_order from public.orders
  where id = p_order_id and deleted_at is not null
  for update;
  if not found then
    raise exception 'O‘chirilgan buyurtma topilmadi.';
  end if;
  update public.orders
  set deleted_at = null, deleted_by = null, deletion_reason = null,
      updated_at = pg_catalog.now()
  where id = p_order_id;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()), 'order_history_restore', v_order.customer_id,
    pg_catalog.jsonb_build_object(
      'order_id', v_order.id,
      'tracking_code', v_order.tracking_code,
      'restored_at', pg_catalog.now()
    )
  );
  return pg_catalog.jsonb_build_object('success', true, 'restored', true);
end;
$function$


CREATE OR REPLACE FUNCTION public.telegram_bot_accept_order(p_chat_id bigint, p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_uid uuid; v_order public.orders%rowtype;
begin
 if coalesce(auth.role(),'') <> 'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 select l.user_id into v_uid from public.telegram_chat_links l where l.telegram_chat_id=p_chat_id;
 if v_uid is null then raise exception 'Telegram akkaunti ilovaga ulanmagan'; end if;
 if not exists(select 1 from public.profiles p where p.id=v_uid and (p.role='courier'::public.app_role or p.courier_enabled=true)
 and p.courier_review='approved'::public.courier_review_status and p.is_available=true) then raise exception 'Faqat tasdiqlangan va ishga chiqqan kuryer buyurtmani qabul qiladi'; end if;
 update public.orders set courier_id=v_uid,status='assigned'::public.order_status,updated_at=pg_catalog.now()
 where id=p_order_id and status='pending'::public.order_status and courier_id is null returning * into v_order;
 if not found then return pg_catalog.jsonb_build_object('success',false,'message','Buyurtma endi mavjud emas'); end if;
 insert into public.order_events(order_id,actor_id,status,note) values(v_order.id,v_uid,'assigned'::public.order_status,'Telegram bot orqali kuryer qabul qildi');
 insert into public.notifications(recipient_id,order_id,notification_type,title,body)
 values(v_order.customer_id,v_order.id,'order_status','Kuryer biriktirildi','Buyurtmangizni kuryer qabul qildi.');
 return pg_catalog.jsonb_build_object('success',true,'order_id',v_order.id,'tracking_code',v_order.tracking_code);
end; $function$


CREATE OR REPLACE FUNCTION public.telegram_bot_create_order(p_chat_id bigint, p_pickup_address text, p_destination_address text, p_parcel_description text, p_weight_grams integer, p_transport_mode text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_uid uuid; v_order_id uuid; v_tracking_code text;
 v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone,''),'[^0-9]','','g');
 v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone,''),'[^0-9]','','g');
begin
 if coalesce(auth.role(),'') <> 'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 select l.user_id into v_uid from public.telegram_chat_links l where l.telegram_chat_id=p_chat_id;
 if v_uid is null then raise exception 'Telegram akkaunti ilovaga ulanmagan'; end if;
 if not exists(select 1 from public.profiles p where p.id=v_uid) then raise exception 'Foydalanuvchi profili topilmadi'; end if;
 if exists(select 1 from public.profiles p where p.id=v_uid and p.role not in ('customer'::public.app_role,'courier'::public.app_role)) then raise exception 'Administrator akkaunti orqali buyurtma yaratib bo‘lmaydi'; end if;
 if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address,''))) not between 5 and 300
 or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address,''))) not between 5 and 300
 or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description,''))) not between 2 and 500
 or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name,''))) not between 2 and 100
 or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name,''))) not between 2 and 100
 or pg_catalog.length(v_sender_digits) not between 9 and 15 or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
  raise exception 'Buyurtma ma’lumotlarini tekshiring';
 end if;
 if p_weight_grams is null or p_weight_grams < 1 or p_weight_grams > 100000 then raise exception 'Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak'; end if;
 if p_transport_mode is null or p_transport_mode not in ('car','scooter','foot') then raise exception 'Transport turi noto‘g‘ri'; end if;
 insert into public.orders(customer_id,pickup_address,destination_address,parcel_description,weight_grams,transport_mode)
 values(v_uid,pg_catalog.btrim(p_pickup_address),pg_catalog.btrim(p_destination_address),pg_catalog.btrim(p_parcel_description),p_weight_grams,p_transport_mode)
 returning id,tracking_code into v_order_id,v_tracking_code;
 insert into public.order_contacts(order_id,sender_name,sender_phone,recipient_name,recipient_phone)
 values(v_order_id,pg_catalog.btrim(p_sender_name),pg_catalog.btrim(p_sender_phone),pg_catalog.btrim(p_recipient_name),pg_catalog.btrim(p_recipient_phone));
 return pg_catalog.jsonb_build_object('success',true,'order_id',v_order_id,'tracking_code',v_tracking_code);
end; $function$


CREATE OR REPLACE FUNCTION public.telegram_bot_link_chat(p_chat_id bigint, p_user_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_chat_id is null or p_chat_id <= 0 or p_user_id is null then
    raise exception 'invalid Telegram identity';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'profile missing';
  end if;

  insert into public.telegram_chat_links(user_id, telegram_chat_id, linked_at)
  values (p_user_id, p_chat_id, now())
  on conflict (user_id) do update
    set telegram_chat_id = excluded.telegram_chat_id, linked_at = now();
  return true;
end;
$function$


CREATE OR REPLACE FUNCTION public.telegram_bot_request_courier(p_chat_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid;
  v_role public.app_role;
  v_enabled boolean;
  v_review public.courier_review_status;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram user is not registered'; end if;

  select p.role, p.courier_enabled, p.courier_review
    into v_role, v_enabled, v_review
  from public.profiles p where p.id = v_uid for update;
  if not found then raise exception 'profile missing'; end if;
  if v_role = 'admin'::public.app_role then
    raise exception 'administrator cannot apply as courier';
  end if;

  if coalesce(v_enabled, false) then
    return pg_catalog.jsonb_build_object('success', true, 'review', v_review::text);
  end if;

  update public.profiles
     set courier_enabled = true,
         courier_review = 'pending'::public.courier_review_status,
         is_available = false,
         updated_at = now()
   where id = v_uid;

  return pg_catalog.jsonb_build_object('success', true, 'review', 'pending');
end;
$function$


CREATE OR REPLACE FUNCTION public.telegram_bot_set_availability(p_chat_id bigint, p_available boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid;
  v_review public.courier_review_status;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram user is not registered'; end if;

  select courier_review into v_review
  from public.profiles
  where id = v_uid and courier_enabled = true
  for update;
  if not found or v_review <> 'approved'::public.courier_review_status then
    raise exception 'Only approved couriers may change availability';
  end if;

  update public.profiles
     set is_available = coalesce(p_available, false), updated_at = now()
   where id = v_uid;
  return pg_catalog.jsonb_build_object('success', true, 'is_available', coalesce(p_available, false));
end;
$function$


CREATE OR REPLACE FUNCTION public.update_my_profile(p_full_name text, p_phone text DEFAULT NULL::text, p_city text DEFAULT NULL::text)
 RETURNS jsonb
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
$function$


CREATE OR REPLACE FUNCTION public.validate_service_city_active_region()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.is_active = true and not exists (
    select 1 from public.service_regions r
    where r.id = new.region_id and r.is_active = true
  ) then
    raise exception 'Faol shahar uchun faol xizmat hududi tanlanishi kerak.';
  end if;
  return new;
end;
$function$


-- PUBLIC ROW LEVEL SECURITY ENABLEMENT
ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.admin_memberships ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ai_agents ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ai_messages ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ai_task_results ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ai_tasks ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.delivery_codes ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_contacts ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.service_cities ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.service_regions ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.tariffs ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.telegram_bot_sessions ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.telegram_chat_links ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.telegram_link_tokens ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.telegram_message_outbox ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.telegram_processed_updates ENABLE ROW LEVEL SECURITY;

-- PUBLIC RLS POLICIES
CREATE POLICY "super admin read audit logs" ON public.admin_audit_logs AS PERMISSIVE FOR SELECT TO authenticated USING (( SELECT is_super_admin() AS is_super_admin));

CREATE POLICY "staff read memberships" ON public.admin_memberships AS PERMISSIVE FOR SELECT TO authenticated USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin() AS is_super_admin)));

CREATE POLICY notifications_read_own ON public.notifications AS PERMISSIVE FOR SELECT TO authenticated USING ((recipient_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY notifications_update_own ON public.notifications AS PERMISSIVE FOR UPDATE TO authenticated USING ((recipient_id = ( SELECT auth.uid() AS uid))) WITH CHECK ((recipient_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY contacts_read_customer_assigned_courier_admin ON public.order_contacts AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM orders o
  WHERE ((o.id = order_contacts.order_id) AND (o.deleted_at IS NULL) AND ((o.customer_id = ( SELECT auth.uid() AS uid)) OR (o.courier_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_admin() AS is_admin))))));

CREATE POLICY events_read_order_participants ON public.order_events AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM orders o
  WHERE ((o.id = order_events.order_id) AND (o.deleted_at IS NULL) AND ((o.customer_id = ( SELECT auth.uid() AS uid)) OR (o.courier_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_admin() AS is_admin))))));

CREATE POLICY orders_read_customer_assigned_admin_or_open_feed ON public.orders AS PERMISSIVE FOR SELECT TO authenticated USING (((deleted_at IS NULL) AND ((customer_id = ( SELECT auth.uid() AS uid)) OR (courier_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_admin() AS is_admin) OR ((status = 'pending'::order_status) AND (courier_id IS NULL) AND ( SELECT is_active_courier() AS is_active_courier)))));

CREATE POLICY profiles_insert_self_customer ON public.profiles AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((id = ( SELECT auth.uid() AS uid)) AND (role = 'customer'::app_role)));

CREATE POLICY profiles_read_self_or_admin ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING (((id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_admin() AS is_admin)));

CREATE POLICY cities_read_active_or_admin ON public.service_cities AS PERMISSIVE FOR SELECT TO authenticated USING (((is_active AND (EXISTS ( SELECT 1
   FROM service_regions r
  WHERE ((r.id = service_cities.region_id) AND (r.is_active = true))))) OR ( SELECT is_admin() AS is_admin)));

CREATE POLICY service_cities_admin_delete ON public.service_cities AS PERMISSIVE FOR DELETE TO authenticated USING (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY service_cities_admin_insert ON public.service_cities AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY service_cities_admin_update ON public.service_cities AS PERMISSIVE FOR UPDATE TO authenticated USING (has_staff_role(ARRAY['super_admin'::text, 'admin'::text])) WITH CHECK (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY regions_read_active_or_admin ON public.service_regions AS PERMISSIVE FOR SELECT TO authenticated USING ((is_active OR ( SELECT is_admin() AS is_admin)));

CREATE POLICY service_regions_admin_delete ON public.service_regions AS PERMISSIVE FOR DELETE TO authenticated USING (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY service_regions_admin_insert ON public.service_regions AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY service_regions_admin_update ON public.service_regions AS PERMISSIVE FOR UPDATE TO authenticated USING (has_staff_role(ARRAY['super_admin'::text, 'admin'::text])) WITH CHECK (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY tariffs_admin_delete ON public.tariffs AS PERMISSIVE FOR DELETE TO authenticated USING (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY tariffs_admin_insert ON public.tariffs AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY tariffs_admin_update ON public.tariffs AS PERMISSIVE FOR UPDATE TO authenticated USING (has_staff_role(ARRAY['super_admin'::text, 'admin'::text])) WITH CHECK (has_staff_role(ARRAY['super_admin'::text, 'admin'::text]));

CREATE POLICY tariffs_read_active_or_admin ON public.tariffs AS PERMISSIVE FOR SELECT TO authenticated USING ((is_active OR ( SELECT is_admin() AS is_admin)));

-- PUBLIC TRIGGERS
CREATE TRIGGER orders_notify_active_couriers AFTER INSERT ON orders FOR EACH ROW WHEN (new.status = 'pending'::order_status) EXECUTE FUNCTION notify_active_couriers_new_order();

CREATE TRIGGER orders_telegram_outbox_insert AFTER INSERT ON orders FOR EACH ROW EXECUTE FUNCTION enqueue_order_telegram_events();

CREATE TRIGGER orders_telegram_outbox_update AFTER UPDATE OF status, courier_id ON orders FOR EACH ROW EXECUTE FUNCTION enqueue_order_telegram_events();

CREATE TRIGGER service_cities_admin_audit AFTER INSERT OR DELETE OR UPDATE ON service_cities FOR EACH ROW EXECUTE FUNCTION audit_admin_catalog_change();

CREATE TRIGGER service_city_validate_active_region BEFORE INSERT OR UPDATE OF region_id, is_active ON service_cities FOR EACH ROW EXECUTE FUNCTION validate_service_city_active_region();

CREATE TRIGGER service_region_disable_child_cities AFTER UPDATE OF is_active ON service_regions FOR EACH ROW EXECUTE FUNCTION disable_cities_when_region_disabled();

CREATE TRIGGER service_regions_admin_audit AFTER INSERT OR DELETE OR UPDATE ON service_regions FOR EACH ROW EXECUTE FUNCTION audit_admin_catalog_change();

CREATE TRIGGER tariffs_admin_audit AFTER INSERT OR DELETE OR UPDATE ON tariffs FOR EACH ROW EXECUTE FUNCTION audit_admin_catalog_change();

-- TABLE PRIVILEGES (information_schema role grants)
GRANT SELECT ON TABLE public.admin_audit_logs TO authenticated;

GRANT DELETE ON TABLE public.admin_audit_logs TO service_role;

GRANT INSERT ON TABLE public.admin_audit_logs TO service_role;

GRANT REFERENCES ON TABLE public.admin_audit_logs TO service_role;

GRANT SELECT ON TABLE public.admin_audit_logs TO service_role;

GRANT TRIGGER ON TABLE public.admin_audit_logs TO service_role;

GRANT TRUNCATE ON TABLE public.admin_audit_logs TO service_role;

GRANT UPDATE ON TABLE public.admin_audit_logs TO service_role;

GRANT SELECT ON TABLE public.admin_memberships TO authenticated;

GRANT DELETE ON TABLE public.admin_memberships TO service_role;

GRANT INSERT ON TABLE public.admin_memberships TO service_role;

GRANT REFERENCES ON TABLE public.admin_memberships TO service_role;

GRANT SELECT ON TABLE public.admin_memberships TO service_role;

GRANT TRIGGER ON TABLE public.admin_memberships TO service_role;

GRANT TRUNCATE ON TABLE public.admin_memberships TO service_role;

GRANT UPDATE ON TABLE public.admin_memberships TO service_role;

GRANT DELETE ON TABLE public.ai_agents TO service_role;

GRANT INSERT ON TABLE public.ai_agents TO service_role;

GRANT REFERENCES ON TABLE public.ai_agents TO service_role;

GRANT SELECT ON TABLE public.ai_agents TO service_role;

GRANT TRIGGER ON TABLE public.ai_agents TO service_role;

GRANT TRUNCATE ON TABLE public.ai_agents TO service_role;

GRANT UPDATE ON TABLE public.ai_agents TO service_role;

GRANT DELETE ON TABLE public.ai_messages TO service_role;

GRANT INSERT ON TABLE public.ai_messages TO service_role;

GRANT REFERENCES ON TABLE public.ai_messages TO service_role;

GRANT SELECT ON TABLE public.ai_messages TO service_role;

GRANT TRIGGER ON TABLE public.ai_messages TO service_role;

GRANT TRUNCATE ON TABLE public.ai_messages TO service_role;

GRANT UPDATE ON TABLE public.ai_messages TO service_role;

GRANT DELETE ON TABLE public.ai_task_results TO service_role;

GRANT INSERT ON TABLE public.ai_task_results TO service_role;

GRANT REFERENCES ON TABLE public.ai_task_results TO service_role;

GRANT SELECT ON TABLE public.ai_task_results TO service_role;

GRANT TRIGGER ON TABLE public.ai_task_results TO service_role;

GRANT TRUNCATE ON TABLE public.ai_task_results TO service_role;

GRANT UPDATE ON TABLE public.ai_task_results TO service_role;

GRANT DELETE ON TABLE public.ai_tasks TO service_role;

GRANT INSERT ON TABLE public.ai_tasks TO service_role;

GRANT REFERENCES ON TABLE public.ai_tasks TO service_role;

GRANT SELECT ON TABLE public.ai_tasks TO service_role;

GRANT TRIGGER ON TABLE public.ai_tasks TO service_role;

GRANT TRUNCATE ON TABLE public.ai_tasks TO service_role;

GRANT UPDATE ON TABLE public.ai_tasks TO service_role;

GRANT DELETE ON TABLE public.delivery_codes TO service_role;

GRANT INSERT ON TABLE public.delivery_codes TO service_role;

GRANT REFERENCES ON TABLE public.delivery_codes TO service_role;

GRANT SELECT ON TABLE public.delivery_codes TO service_role;

GRANT TRIGGER ON TABLE public.delivery_codes TO service_role;

GRANT TRUNCATE ON TABLE public.delivery_codes TO service_role;

GRANT UPDATE ON TABLE public.delivery_codes TO service_role;

GRANT SELECT ON TABLE public.notifications TO authenticated;

GRANT DELETE ON TABLE public.notifications TO service_role;

GRANT INSERT ON TABLE public.notifications TO service_role;

GRANT REFERENCES ON TABLE public.notifications TO service_role;

GRANT SELECT ON TABLE public.notifications TO service_role;

GRANT TRIGGER ON TABLE public.notifications TO service_role;

GRANT TRUNCATE ON TABLE public.notifications TO service_role;

GRANT UPDATE ON TABLE public.notifications TO service_role;

GRANT SELECT ON TABLE public.order_contacts TO authenticated;

GRANT DELETE ON TABLE public.order_contacts TO service_role;

GRANT INSERT ON TABLE public.order_contacts TO service_role;

GRANT REFERENCES ON TABLE public.order_contacts TO service_role;

GRANT SELECT ON TABLE public.order_contacts TO service_role;

GRANT TRIGGER ON TABLE public.order_contacts TO service_role;

GRANT TRUNCATE ON TABLE public.order_contacts TO service_role;

GRANT UPDATE ON TABLE public.order_contacts TO service_role;

GRANT SELECT ON TABLE public.order_events TO authenticated;

GRANT DELETE ON TABLE public.order_events TO service_role;

GRANT INSERT ON TABLE public.order_events TO service_role;

GRANT REFERENCES ON TABLE public.order_events TO service_role;

GRANT SELECT ON TABLE public.order_events TO service_role;

GRANT TRIGGER ON TABLE public.order_events TO service_role;

GRANT TRUNCATE ON TABLE public.order_events TO service_role;

GRANT UPDATE ON TABLE public.order_events TO service_role;

GRANT SELECT ON TABLE public.orders TO authenticated;

GRANT DELETE ON TABLE public.orders TO service_role;

GRANT INSERT ON TABLE public.orders TO service_role;

GRANT REFERENCES ON TABLE public.orders TO service_role;

GRANT SELECT ON TABLE public.orders TO service_role;

GRANT TRIGGER ON TABLE public.orders TO service_role;

GRANT TRUNCATE ON TABLE public.orders TO service_role;

GRANT UPDATE ON TABLE public.orders TO service_role;

GRANT INSERT ON TABLE public.profiles TO authenticated;

GRANT SELECT ON TABLE public.profiles TO authenticated;

GRANT DELETE ON TABLE public.profiles TO service_role;

GRANT INSERT ON TABLE public.profiles TO service_role;

GRANT REFERENCES ON TABLE public.profiles TO service_role;

GRANT SELECT ON TABLE public.profiles TO service_role;

GRANT TRIGGER ON TABLE public.profiles TO service_role;

GRANT TRUNCATE ON TABLE public.profiles TO service_role;

GRANT UPDATE ON TABLE public.profiles TO service_role;

GRANT DELETE ON TABLE public.service_cities TO authenticated;

GRANT INSERT ON TABLE public.service_cities TO authenticated;

GRANT SELECT ON TABLE public.service_cities TO authenticated;

GRANT UPDATE ON TABLE public.service_cities TO authenticated;

GRANT DELETE ON TABLE public.service_cities TO service_role;

GRANT INSERT ON TABLE public.service_cities TO service_role;

GRANT REFERENCES ON TABLE public.service_cities TO service_role;

GRANT SELECT ON TABLE public.service_cities TO service_role;

GRANT TRIGGER ON TABLE public.service_cities TO service_role;

GRANT TRUNCATE ON TABLE public.service_cities TO service_role;

GRANT UPDATE ON TABLE public.service_cities TO service_role;

GRANT SELECT ON TABLE public.service_regions TO anon;

GRANT DELETE ON TABLE public.service_regions TO authenticated;

GRANT INSERT ON TABLE public.service_regions TO authenticated;

GRANT SELECT ON TABLE public.service_regions TO authenticated;

GRANT UPDATE ON TABLE public.service_regions TO authenticated;

GRANT DELETE ON TABLE public.service_regions TO service_role;

GRANT INSERT ON TABLE public.service_regions TO service_role;

GRANT REFERENCES ON TABLE public.service_regions TO service_role;

GRANT SELECT ON TABLE public.service_regions TO service_role;

GRANT TRIGGER ON TABLE public.service_regions TO service_role;

GRANT TRUNCATE ON TABLE public.service_regions TO service_role;

GRANT UPDATE ON TABLE public.service_regions TO service_role;

GRANT DELETE ON TABLE public.tariffs TO authenticated;

GRANT INSERT ON TABLE public.tariffs TO authenticated;

GRANT SELECT ON TABLE public.tariffs TO authenticated;

GRANT UPDATE ON TABLE public.tariffs TO authenticated;

GRANT DELETE ON TABLE public.tariffs TO service_role;

GRANT INSERT ON TABLE public.tariffs TO service_role;

GRANT REFERENCES ON TABLE public.tariffs TO service_role;

GRANT SELECT ON TABLE public.tariffs TO service_role;

GRANT TRIGGER ON TABLE public.tariffs TO service_role;

GRANT TRUNCATE ON TABLE public.tariffs TO service_role;

GRANT UPDATE ON TABLE public.tariffs TO service_role;

GRANT DELETE ON TABLE public.telegram_bot_sessions TO service_role;

GRANT INSERT ON TABLE public.telegram_bot_sessions TO service_role;

GRANT REFERENCES ON TABLE public.telegram_bot_sessions TO service_role;

GRANT SELECT ON TABLE public.telegram_bot_sessions TO service_role;

GRANT TRIGGER ON TABLE public.telegram_bot_sessions TO service_role;

GRANT TRUNCATE ON TABLE public.telegram_bot_sessions TO service_role;

GRANT UPDATE ON TABLE public.telegram_bot_sessions TO service_role;

GRANT DELETE ON TABLE public.telegram_chat_links TO service_role;

GRANT INSERT ON TABLE public.telegram_chat_links TO service_role;

GRANT REFERENCES ON TABLE public.telegram_chat_links TO service_role;

GRANT SELECT ON TABLE public.telegram_chat_links TO service_role;

GRANT TRIGGER ON TABLE public.telegram_chat_links TO service_role;

GRANT TRUNCATE ON TABLE public.telegram_chat_links TO service_role;

GRANT UPDATE ON TABLE public.telegram_chat_links TO service_role;

GRANT DELETE ON TABLE public.telegram_link_tokens TO service_role;

GRANT INSERT ON TABLE public.telegram_link_tokens TO service_role;

GRANT REFERENCES ON TABLE public.telegram_link_tokens TO service_role;

GRANT SELECT ON TABLE public.telegram_link_tokens TO service_role;

GRANT TRIGGER ON TABLE public.telegram_link_tokens TO service_role;

GRANT TRUNCATE ON TABLE public.telegram_link_tokens TO service_role;

GRANT UPDATE ON TABLE public.telegram_link_tokens TO service_role;

GRANT DELETE ON TABLE public.telegram_message_outbox TO service_role;

GRANT INSERT ON TABLE public.telegram_message_outbox TO service_role;

GRANT REFERENCES ON TABLE public.telegram_message_outbox TO service_role;

GRANT SELECT ON TABLE public.telegram_message_outbox TO service_role;

GRANT TRIGGER ON TABLE public.telegram_message_outbox TO service_role;

GRANT TRUNCATE ON TABLE public.telegram_message_outbox TO service_role;

GRANT UPDATE ON TABLE public.telegram_message_outbox TO service_role;

GRANT DELETE ON TABLE public.telegram_processed_updates TO service_role;

GRANT INSERT ON TABLE public.telegram_processed_updates TO service_role;

GRANT REFERENCES ON TABLE public.telegram_processed_updates TO service_role;

GRANT SELECT ON TABLE public.telegram_processed_updates TO service_role;

GRANT TRIGGER ON TABLE public.telegram_processed_updates TO service_role;

GRANT TRUNCATE ON TABLE public.telegram_processed_updates TO service_role;

GRANT UPDATE ON TABLE public.telegram_processed_updates TO service_role;

-- FUNCTION EXECUTE PRIVILEGES
GRANT EXECUTE ON FUNCTION public.accept_order(p_order_id uuid) TO postgres;

GRANT EXECUTE ON FUNCTION public.accept_order(p_order_id uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION public.accept_order(p_order_id uuid) TO service_role;

GRANT EXECUTE ON FUNCTION public.admin_dashboard_summary() TO postgres;

GRANT EXECUTE ON FUNCTION public.admin_dashboard_summary() TO authenticated;

GRANT EXECUTE ON FUNCTION public.admin_dashboard_summary() TO service_role;

GRANT EXECUTE ON FUNCTION public.admin_manage_order(p_order_id uuid, p_action text, p_courier_id uuid, p_note text) TO postgres;

GRANT EXECUTE ON FUNCTION public.admin_manage_order(p_order_id uuid, p_action text, p_courier_id uuid, p_note text) TO authenticated;

GRANT EXECUTE ON FUNCTION public.admin_manage_order(p_order_id uuid, p_action text, p_courier_id uuid, p_note text) TO service_role;

GRANT EXECUTE ON FUNCTION public.admin_set_courier_availability(p_profile_id uuid, p_available boolean, p_note text) TO postgres;

GRANT EXECUTE ON FUNCTION public.admin_set_courier_availability(p_profile_id uuid, p_available boolean, p_note text) TO authenticated;

GRANT EXECUTE ON FUNCTION public.admin_set_courier_availability(p_profile_id uuid, p_available boolean, p_note text) TO service_role;

GRANT EXECUTE ON FUNCTION public.admin_set_courier_review(p_profile_id uuid, p_review courier_review_status) TO postgres;

GRANT EXECUTE ON FUNCTION public.admin_set_courier_review(p_profile_id uuid, p_review courier_review_status) TO authenticated;

GRANT EXECUTE ON FUNCTION public.admin_set_courier_review(p_profile_id uuid, p_review courier_review_status) TO service_role;

GRANT EXECUTE ON FUNCTION public.advance_delivery_status(p_order_id uuid, p_next_status order_status) TO postgres;

GRANT EXECUTE ON FUNCTION public.advance_delivery_status(p_order_id uuid, p_next_status order_status) TO authenticated;

GRANT EXECUTE ON FUNCTION public.advance_delivery_status(p_order_id uuid, p_next_status order_status) TO service_role;

GRANT EXECUTE ON FUNCTION public.audit_admin_catalog_change() TO postgres;

GRANT EXECUTE ON FUNCTION public.audit_admin_catalog_change() TO service_role;

GRANT EXECUTE ON FUNCTION public.claim_telegram_outbox(p_limit integer) TO postgres;

GRANT EXECUTE ON FUNCTION public.claim_telegram_outbox(p_limit integer) TO service_role;

GRANT EXECUTE ON FUNCTION public.claim_telegram_update(p_update_id bigint) TO postgres;

GRANT EXECUTE ON FUNCTION public.claim_telegram_update(p_update_id bigint) TO service_role;

GRANT EXECUTE ON FUNCTION public.complete_telegram_outbox(p_id bigint) TO postgres;

GRANT EXECUTE ON FUNCTION public.complete_telegram_outbox(p_id bigint) TO service_role;

GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(p_order_id uuid, p_code text) TO postgres;

GRANT EXECUTE ON FUNCTION public.confirm_delivery_code(p_order_id uuid, p_code text) TO service_role;

GRANT EXECUTE ON FUNCTION public.consume_telegram_link_token(p_token_hash text, p_chat_id bigint) TO postgres;

GRANT EXECUTE ON FUNCTION public.consume_telegram_link_token(p_token_hash text, p_chat_id bigint) TO service_role;

GRANT EXECUTE ON FUNCTION public.create_order(p_pickup_address text, p_destination_address text, p_parcel_description text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text, p_weight_grams integer) TO postgres;

GRANT EXECUTE ON FUNCTION public.create_order(p_pickup_address text, p_destination_address text, p_parcel_description text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text, p_weight_grams integer) TO authenticated;

GRANT EXECUTE ON FUNCTION public.create_order(p_pickup_address text, p_destination_address text, p_parcel_description text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text, p_weight_grams integer) TO service_role;

GRANT EXECUTE ON FUNCTION public.customer_cancel_order(p_order_id uuid) TO postgres;

GRANT EXECUTE ON FUNCTION public.customer_cancel_order(p_order_id uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION public.customer_cancel_order(p_order_id uuid) TO service_role;

GRANT EXECUTE ON FUNCTION public.disable_cities_when_region_disabled() TO postgres;

GRANT EXECUTE ON FUNCTION public.disable_cities_when_region_disabled() TO service_role;

GRANT EXECUTE ON FUNCTION public.enqueue_order_telegram_events() TO postgres;

GRANT EXECUTE ON FUNCTION public.enqueue_order_telegram_events() TO service_role;

GRANT EXECUTE ON FUNCTION public.enqueue_telegram_message(p_order_id uuid, p_chat_id bigint, p_event_type text, p_dedupe_key text, p_message_text text) TO postgres;

GRANT EXECUTE ON FUNCTION public.enqueue_telegram_message(p_order_id uuid, p_chat_id bigint, p_event_type text, p_dedupe_key text, p_message_text text) TO service_role;

GRANT EXECUTE ON FUNCTION public.fail_telegram_outbox(p_id bigint, p_error text) TO postgres;

GRANT EXECUTE ON FUNCTION public.fail_telegram_outbox(p_id bigint, p_error text) TO service_role;

GRANT EXECUTE ON FUNCTION public.get_my_admin_membership() TO postgres;

GRANT EXECUTE ON FUNCTION public.get_my_admin_membership() TO authenticated;

GRANT EXECUTE ON FUNCTION public.get_my_admin_membership() TO service_role;

GRANT EXECUTE ON FUNCTION public.get_telegram_runtime_secret(p_name text) TO postgres;

GRANT EXECUTE ON FUNCTION public.get_telegram_runtime_secret(p_name text) TO service_role;

GRANT EXECUTE ON FUNCTION public.handle_new_user() TO postgres;

GRANT EXECUTE ON FUNCTION public.handle_new_user() TO service_role;

GRANT EXECUTE ON FUNCTION public.has_staff_role(p_allowed_roles text[]) TO postgres;

GRANT EXECUTE ON FUNCTION public.has_staff_role(p_allowed_roles text[]) TO authenticated;

GRANT EXECUTE ON FUNCTION public.has_staff_role(p_allowed_roles text[]) TO service_role;

GRANT EXECUTE ON FUNCTION public.is_active_courier() TO postgres;

GRANT EXECUTE ON FUNCTION public.is_active_courier() TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_active_courier() TO service_role;

GRANT EXECUTE ON FUNCTION public.is_admin() TO postgres;

GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_admin() TO service_role;

GRANT EXECUTE ON FUNCTION public.is_approved_available_courier() TO postgres;

GRANT EXECUTE ON FUNCTION public.is_approved_available_courier() TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_approved_available_courier() TO service_role;

GRANT EXECUTE ON FUNCTION public.is_super_admin() TO postgres;

GRANT EXECUTE ON FUNCTION public.is_super_admin() TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_super_admin() TO service_role;

GRANT EXECUTE ON FUNCTION public.notify_active_couriers_new_order() TO postgres;

GRANT EXECUTE ON FUNCTION public.notify_active_couriers_new_order() TO service_role;

GRANT EXECUTE ON FUNCTION public.register_as_courier(p_full_name text, p_phone text, p_city text) TO postgres;

GRANT EXECUTE ON FUNCTION public.register_as_courier(p_full_name text, p_phone text, p_city text) TO authenticated;

GRANT EXECUTE ON FUNCTION public.register_as_courier(p_full_name text, p_phone text, p_city text) TO service_role;

GRANT EXECUTE ON FUNCTION public.release_telegram_update(p_update_id bigint) TO postgres;

GRANT EXECUTE ON FUNCTION public.release_telegram_update(p_update_id bigint) TO service_role;

GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(p_order_id uuid) TO postgres;

GRANT EXECUTE ON FUNCTION public.request_delivery_confirmation(p_order_id uuid) TO service_role;

GRANT EXECUTE ON FUNCTION public.set_courier_availability(p_available boolean) TO postgres;

GRANT EXECUTE ON FUNCTION public.set_courier_availability(p_available boolean) TO authenticated;

GRANT EXECUTE ON FUNCTION public.set_courier_availability(p_available boolean) TO service_role;

GRANT EXECUTE ON FUNCTION public.super_admin_delete_order(p_order_id uuid, p_reason text) TO postgres;

GRANT EXECUTE ON FUNCTION public.super_admin_delete_order(p_order_id uuid, p_reason text) TO authenticated;

GRANT EXECUTE ON FUNCTION public.super_admin_delete_order(p_order_id uuid, p_reason text) TO service_role;

GRANT EXECUTE ON FUNCTION public.super_admin_list_deleted_orders() TO postgres;

GRANT EXECUTE ON FUNCTION public.super_admin_list_deleted_orders() TO authenticated;

GRANT EXECUTE ON FUNCTION public.super_admin_list_deleted_orders() TO service_role;

GRANT EXECUTE ON FUNCTION public.super_admin_manage_staff(p_user_id uuid, p_staff_role text, p_is_active boolean) TO postgres;

GRANT EXECUTE ON FUNCTION public.super_admin_manage_staff(p_user_id uuid, p_staff_role text, p_is_active boolean) TO authenticated;

GRANT EXECUTE ON FUNCTION public.super_admin_manage_staff(p_user_id uuid, p_staff_role text, p_is_active boolean) TO service_role;

GRANT EXECUTE ON FUNCTION public.super_admin_restore_order(p_order_id uuid) TO postgres;

GRANT EXECUTE ON FUNCTION public.super_admin_restore_order(p_order_id uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION public.super_admin_restore_order(p_order_id uuid) TO service_role;

GRANT EXECUTE ON FUNCTION public.telegram_bot_accept_order(p_chat_id bigint, p_order_id uuid) TO postgres;

GRANT EXECUTE ON FUNCTION public.telegram_bot_accept_order(p_chat_id bigint, p_order_id uuid) TO service_role;

GRANT EXECUTE ON FUNCTION public.telegram_bot_create_order(p_chat_id bigint, p_pickup_address text, p_destination_address text, p_parcel_description text, p_weight_grams integer, p_transport_mode text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text) TO postgres;

GRANT EXECUTE ON FUNCTION public.telegram_bot_create_order(p_chat_id bigint, p_pickup_address text, p_destination_address text, p_parcel_description text, p_weight_grams integer, p_transport_mode text, p_sender_name text, p_sender_phone text, p_recipient_name text, p_recipient_phone text) TO service_role;

GRANT EXECUTE ON FUNCTION public.telegram_bot_link_chat(p_chat_id bigint, p_user_id uuid) TO postgres;

GRANT EXECUTE ON FUNCTION public.telegram_bot_link_chat(p_chat_id bigint, p_user_id uuid) TO service_role;

GRANT EXECUTE ON FUNCTION public.telegram_bot_request_courier(p_chat_id bigint) TO postgres;

GRANT EXECUTE ON FUNCTION public.telegram_bot_request_courier(p_chat_id bigint) TO service_role;

GRANT EXECUTE ON FUNCTION public.telegram_bot_set_availability(p_chat_id bigint, p_available boolean) TO postgres;

GRANT EXECUTE ON FUNCTION public.telegram_bot_set_availability(p_chat_id bigint, p_available boolean) TO service_role;

GRANT EXECUTE ON FUNCTION public.update_my_profile(p_full_name text, p_phone text, p_city text) TO postgres;

GRANT EXECUTE ON FUNCTION public.update_my_profile(p_full_name text, p_phone text, p_city text) TO authenticated;

GRANT EXECUTE ON FUNCTION public.update_my_profile(p_full_name text, p_phone text, p_city text) TO service_role;

GRANT EXECUTE ON FUNCTION public.validate_service_city_active_region() TO postgres;

GRANT EXECUTE ON FUNCTION public.validate_service_city_active_region() TO service_role;

-- END OF CATALOG SNAPSHOT
