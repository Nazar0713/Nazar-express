create or replace function public.is_approved_available_courier()
returns boolean language sql stable security definer
set search_path = ''
set row_security = 'off'
as $$
  select exists (
    select 1 from public.profiles p
    where p.id=(select auth.uid())
      and p.role='courier'::public.app_role
      and p.courier_review='approved'::public.courier_review_status
      and p.is_available=true
  );
$$;
revoke all on function public.is_approved_available_courier() from public,anon;
grant execute on function public.is_approved_available_courier() to authenticated;
