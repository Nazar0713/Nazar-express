-- Staff-only order contact lookup.
-- Customer/courier clients retain column-level access to names only.
-- Admin, operator, supervisor and super_admin can retrieve phone numbers
-- through this SECURITY DEFINER RPC after an explicit staff-role check.

begin;

create or replace function public.admin_get_order_contact_details(p_order_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_contacts jsonb;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(
       array['super_admin', 'admin', 'operator', 'supervisor']::text[]
     ) then
    raise exception 'Administrator access required'
      using errcode = '42501';
  end if;

  if p_order_id is null then
    raise exception 'Order ID is required';
  end if;

  select pg_catalog.jsonb_build_object(
    'order_id', c.order_id,
    'sender_name', c.sender_name,
    'sender_phone', c.sender_phone,
    'recipient_name', c.recipient_name,
    'recipient_phone', c.recipient_phone
  )
    into v_contacts
    from public.order_contacts c
   where c.order_id = p_order_id;

  if v_contacts is null then
    raise exception 'Order contact details not found';
  end if;

  return v_contacts;
end;
$function$;

revoke all on function public.admin_get_order_contact_details(uuid)
  from public, anon;
grant execute on function public.admin_get_order_contact_details(uuid)
  to authenticated;

commit;
