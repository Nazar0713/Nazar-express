-- Keep participant phone numbers server-side. All active staff can retrieve
-- names for all active orders; only super admins and admins can retrieve phones.
-- Customers/couriers receive names only for their own orders.
create or replace function public.get_order_contacts(p_order_ids uuid[])
returns table (
  order_id uuid,
  sender_name text,
  sender_phone text,
  recipient_name text,
  recipient_phone text
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_can_view_all_contacts boolean;
  v_can_view_phones boolean;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if coalesce(pg_catalog.cardinality(p_order_ids), 0) > 100 then
    raise exception 'Too many order IDs';
  end if;

  v_can_view_all_contacts := public.has_staff_role(
    array['super_admin','admin','operator','supervisor']::text[]
  );
  v_can_view_phones := public.has_staff_role(
    array['super_admin','admin']::text[]
  );

  return query
  select
    c.order_id,
    c.sender_name,
    case when v_can_view_phones then c.sender_phone else null::text end,
    c.recipient_name,
    case when v_can_view_phones then c.recipient_phone else null::text end
  from public.order_contacts c
  join public.orders o on o.id = c.order_id
  where c.order_id = any(coalesce(p_order_ids, array[]::uuid[]))
    and o.deleted_at is null
    and (
      o.customer_id = v_uid
      or o.courier_id = v_uid
      or v_can_view_all_contacts
    );
end;
$function$;

revoke all on function public.get_order_contacts(uuid[]) from public, anon;
grant execute on function public.get_order_contacts(uuid[]) to authenticated;

-- The Flutter clients must use the scoped RPC above, not read raw contact rows.
-- Remove the old participant policy as defense in depth: no API role should
-- ever read raw contact rows directly, even if a table grant is added later.
alter table public.order_contacts enable row level security;
drop policy if exists "contacts_read_customer_assigned_courier_admin"
  on public.order_contacts;
revoke all on table public.order_contacts from public, anon, authenticated;
