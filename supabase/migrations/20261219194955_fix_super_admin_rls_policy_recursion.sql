-- Avoid recursive RLS evaluation when Super Admin reads staff memberships or audit logs.
create or replace function public.is_super_admin()
returns boolean
language sql stable security definer
set search_path = ''
set row_security = 'off'
as $$
  select exists (
    select 1 from public.admin_memberships m
    where m.user_id = (select auth.uid())
      and m.staff_role = 'super_admin'
      and m.is_active = true
  );
$$;
revoke all on function public.is_super_admin() from public, anon;
grant execute on function public.is_super_admin() to authenticated;

drop policy if exists "super admin read memberships" on public.admin_memberships;
create policy "super admin read memberships"
on public.admin_memberships for select to authenticated
using ((select public.is_super_admin()));

drop policy if exists "super admin read audit logs" on public.admin_audit_logs;
create policy "super admin read audit logs"
on public.admin_audit_logs for select to authenticated
using ((select public.is_super_admin()));
