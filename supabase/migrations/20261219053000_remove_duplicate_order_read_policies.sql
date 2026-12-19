-- Keep the existing canonical policies, which already include admin access
-- and the is_active_courier() helper for the open courier feed.
drop policy if exists orders_select_customer_or_courier on public.orders;
drop policy if exists profiles_select_own on public.profiles;
drop policy if exists order_contacts_select_participants on public.order_contacts;
