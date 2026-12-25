-- Nazar Express: private, order-scoped courier GPS tracking.
create table if not exists public.courier_locations (
  order_id uuid primary key references public.orders(id) on delete cascade,
  courier_id uuid not null references public.profiles(id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_m double precision check (accuracy_m is null or accuracy_m between 0 and 10000),
  recorded_at timestamptz not null default now()
);
create index if not exists courier_locations_courier_id_idx on public.courier_locations(courier_id);
alter table public.courier_locations enable row level security;

drop policy if exists "assigned customers and staff read courier locations" on public.courier_locations;
create policy "assigned customers and staff read courier locations"
on public.courier_locations for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = courier_locations.order_id
      and o.courier_id = auth.uid()
      and o.deleted_at is null
      and o.status in ('assigned','picked_up','in_transit','awaiting_confirmation')
  )
  or exists (
    select 1 from public.orders o
    where o.id = courier_locations.order_id
      and o.customer_id = auth.uid()
      and o.deleted_at is null
      and o.status in ('assigned','picked_up','in_transit','awaiting_confirmation')
  )
  or exists (
    select 1 from public.orders o
    where o.id = courier_locations.order_id
      and o.deleted_at is null
      and public.has_staff_role(array['super_admin','admin','operator','supervisor'])
  )
);

revoke insert, update, delete on public.courier_locations from anon, authenticated;
grant select on public.courier_locations to authenticated;

create or replace function public.update_my_courier_location(
  p_order_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_accuracy_m double precision default null
) returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_latitude is null or p_longitude is null
     or p_latitude < -90 or p_latitude > 90
     or p_longitude < -180 or p_longitude > 180 then
    raise exception 'Invalid coordinates';
  end if;
  if p_accuracy_m is not null and (p_accuracy_m < 0 or p_accuracy_m > 10000) then
    raise exception 'Invalid accuracy';
  end if;

  if not exists (
    select 1 from public.orders o
    where o.id = p_order_id
      and o.courier_id = v_uid
      and o.deleted_at is null
      and o.status in ('assigned','picked_up','in_transit')
  ) then
    raise exception 'No active assigned delivery';
  end if;

  insert into public.courier_locations(order_id,courier_id,latitude,longitude,accuracy_m,recorded_at)
  values (p_order_id,v_uid,p_latitude,p_longitude,p_accuracy_m,now())
  on conflict (order_id) do update
    set courier_id = excluded.courier_id,
        latitude = excluded.latitude,
        longitude = excluded.longitude,
        accuracy_m = excluded.accuracy_m,
        recorded_at = excluded.recorded_at;
  return true;
end;
$$;
revoke all on function public.update_my_courier_location(uuid,double precision,double precision,double precision) from public, anon;
grant execute on function public.update_my_courier_location(uuid,double precision,double precision,double precision) to authenticated;

-- Realtime is used only for the current order's latest location.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'courier_locations'
  ) then
    alter publication supabase_realtime add table public.courier_locations;
  end if;
end $$;
