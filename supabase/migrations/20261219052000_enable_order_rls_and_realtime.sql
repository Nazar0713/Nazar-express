-- Restrict customer, courier, and contact records to the signed-in user.
alter table public.profiles enable row level security;
alter table public.orders enable row level security;
alter table public.order_contacts enable row level security;

drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own
on public.profiles for select to authenticated
using (id = auth.uid());

drop policy if exists orders_select_customer_or_courier on public.orders;
create policy orders_select_customer_or_courier
on public.orders for select to authenticated
using (
  customer_id = auth.uid()
  or courier_id = auth.uid()
  or (
    status = 'pending'::public.order_status
    and courier_id is null
    and exists (
      select 1
      from public.profiles p
      where p.id = auth.uid()
        and p.role = 'courier'::public.app_role
        and p.is_available = true
    )
  )
);

drop policy if exists order_contacts_select_participants on public.order_contacts;
create policy order_contacts_select_participants
on public.order_contacts for select to authenticated
using (
  exists (
    select 1
    from public.orders o
    where o.id = order_contacts.order_id
      and (o.customer_id = auth.uid() or o.courier_id = auth.uid())
  )
);

-- Realtime events are filtered by the SELECT policies above.
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'orders'
  ) then
    alter publication supabase_realtime add table public.orders;
  end if;
end
$$;
