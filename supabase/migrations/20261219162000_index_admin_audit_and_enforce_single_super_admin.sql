create unique index if not exists admin_memberships_single_active_super_admin_idx
on public.admin_memberships (staff_role)
where staff_role = 'super_admin' and is_active = true;

create index if not exists admin_audit_logs_created_at_idx
on public.admin_audit_logs (created_at desc);

create index if not exists admin_audit_logs_actor_created_idx
on public.admin_audit_logs (actor_id, created_at desc);

create index if not exists admin_memberships_active_role_idx
on public.admin_memberships (is_active, staff_role);