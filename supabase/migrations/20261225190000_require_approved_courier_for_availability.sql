-- Prevent pending or rejected couriers from appearing in the open-order feed.
-- Availability is not an approval mechanism: only approved couriers may go online.

create or replace function public.is_active_courier()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = off
as $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
      and p.is_available = true
  );
$function$;

create or replace function public.set_courier_availability(p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_review public.courier_review_status;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if p_available is null then
    raise exception 'Availability value is required';
  end if;

  select p.courier_review
    into v_review
    from public.profiles p
   where p.id = v_uid
     and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
   for update;

  if not found then
    raise exception 'Avval kuryer sifatida ro‘yxatdan o‘ting';
  end if;

  if p_available and v_review is distinct from 'approved'::public.courier_review_status then
    raise exception 'Faqat tasdiqlangan kuryer ishga chiqishi mumkin.';
  end if;

  update public.profiles
     set is_available = p_available,
         updated_at = pg_catalog.now()
   where id = v_uid;

  return pg_catalog.jsonb_build_object('success', true, 'is_available', p_available);
end;
$function$;

revoke all on function public.is_active_courier() from public, anon, authenticated;
grant execute on function public.is_active_courier() to authenticated, service_role;

revoke all on function public.set_courier_availability(boolean) from public, anon, authenticated;
grant execute on function public.set_courier_availability(boolean) to authenticated, service_role;
