create index if not exists admin_audit_logs_target_user_id_idx
on public.admin_audit_logs(target_user_id);

create index if not exists admin_memberships_created_by_idx
on public.admin_memberships(created_by);

drop policy if exists "staff read own membership" on public.admin_memberships;
drop policy if exists "super admin read memberships" on public.admin_memberships;
create policy "staff read memberships"
on public.admin_memberships
for select to authenticated
using (user_id = (select auth.uid()) or (select public.is_super_admin()));
