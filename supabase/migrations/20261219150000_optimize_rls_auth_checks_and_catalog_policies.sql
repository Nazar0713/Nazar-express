-- Optimize RLS auth checks and avoid overlapping catalog policies.
-- Keep all existing access rules; cache stable auth helpers per statement.

DROP POLICY IF EXISTS notifications_read_own ON public.notifications;
CREATE POLICY notifications_read_own ON public.notifications
  FOR SELECT TO authenticated
  USING (recipient_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS notifications_update_own ON public.notifications;
CREATE POLICY notifications_update_own ON public.notifications
  FOR UPDATE TO authenticated
  USING (recipient_id = (SELECT auth.uid()))
  WITH CHECK (recipient_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS contacts_read_customer_assigned_courier_admin ON public.order_contacts;
CREATE POLICY contacts_read_customer_assigned_courier_admin ON public.order_contacts
  FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_contacts.order_id
      AND (o.customer_id = (SELECT auth.uid())
        OR o.courier_id = (SELECT auth.uid())
        OR (SELECT public.is_admin()))
  ));

DROP POLICY IF EXISTS customer_insert_contacts_for_own_pending_order ON public.order_contacts;
CREATE POLICY customer_insert_contacts_for_own_pending_order ON public.order_contacts
  FOR INSERT TO authenticated
  WITH CHECK (EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_contacts.order_id
      AND o.customer_id = (SELECT auth.uid())
      AND o.status = 'pending'::public.order_status
      AND o.courier_id IS NULL
  ));

DROP POLICY IF EXISTS events_read_order_participants ON public.order_events;
CREATE POLICY events_read_order_participants ON public.order_events
  FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_events.order_id
      AND (o.customer_id = (SELECT auth.uid())
        OR o.courier_id = (SELECT auth.uid())
        OR (SELECT public.is_admin()))
  ));

DROP POLICY IF EXISTS customer_create_own_pending_order ON public.orders;
CREATE POLICY customer_create_own_pending_order ON public.orders
  FOR INSERT TO authenticated
  WITH CHECK (
    customer_id = (SELECT auth.uid())
    AND courier_id IS NULL
    AND status = 'pending'::public.order_status
  );

DROP POLICY IF EXISTS orders_read_customer_assigned_admin_or_open_feed ON public.orders;
CREATE POLICY orders_read_customer_assigned_admin_or_open_feed ON public.orders
  FOR SELECT TO authenticated
  USING (
    customer_id = (SELECT auth.uid())
    OR courier_id = (SELECT auth.uid())
    OR (SELECT public.is_admin())
    OR (
      status = 'pending'::public.order_status
      AND courier_id IS NULL
      AND (SELECT public.is_active_courier())
    )
  );

DROP POLICY IF EXISTS profiles_insert_self_customer ON public.profiles;
CREATE POLICY profiles_insert_self_customer ON public.profiles
  FOR INSERT TO authenticated
  WITH CHECK (id = (SELECT auth.uid()) AND role = 'customer'::public.app_role);

DROP POLICY IF EXISTS profiles_read_self_or_admin ON public.profiles;
CREATE POLICY profiles_read_self_or_admin ON public.profiles
  FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS service_regions_admin_manage ON public.service_regions;
CREATE POLICY service_regions_admin_insert ON public.service_regions
  FOR INSERT TO authenticated WITH CHECK ((SELECT public.is_admin()));
CREATE POLICY service_regions_admin_update ON public.service_regions
  FOR UPDATE TO authenticated
  USING ((SELECT public.is_admin())) WITH CHECK ((SELECT public.is_admin()));
CREATE POLICY service_regions_admin_delete ON public.service_regions
  FOR DELETE TO authenticated USING ((SELECT public.is_admin()));

DROP POLICY IF EXISTS tariffs_admin_manage ON public.tariffs;
CREATE POLICY tariffs_admin_insert ON public.tariffs
  FOR INSERT TO authenticated WITH CHECK ((SELECT public.is_admin()));
CREATE POLICY tariffs_admin_update ON public.tariffs
  FOR UPDATE TO authenticated
  USING ((SELECT public.is_admin())) WITH CHECK ((SELECT public.is_admin()));
CREATE POLICY tariffs_admin_delete ON public.tariffs
  FOR DELETE TO authenticated USING ((SELECT public.is_admin()));

DROP POLICY IF EXISTS regions_read_active_or_admin ON public.service_regions;
CREATE POLICY regions_read_active_or_admin ON public.service_regions
  FOR SELECT TO authenticated
  USING (is_active OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS tariffs_read_active_or_admin ON public.tariffs;
CREATE POLICY tariffs_read_active_or_admin ON public.tariffs
  FOR SELECT TO authenticated
  USING (is_active OR (SELECT public.is_admin()));
