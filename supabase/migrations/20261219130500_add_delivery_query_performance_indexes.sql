-- Cover frequently joined foreign keys and user notification feed ordering.
create index if not exists notifications_order_id_idx
  on public.notifications (order_id);
create index if not exists notifications_recipient_created_idx
  on public.notifications (recipient_id, created_at desc);
create index if not exists order_events_actor_id_idx
  on public.order_events (actor_id);
create index if not exists orders_pickup_city_id_idx
  on public.orders (pickup_city_id);
create index if not exists orders_pickup_region_id_idx
  on public.orders (pickup_region_id);
create index if not exists orders_destination_city_id_idx
  on public.orders (destination_city_id);
create index if not exists orders_destination_region_id_idx
  on public.orders (destination_region_id);
