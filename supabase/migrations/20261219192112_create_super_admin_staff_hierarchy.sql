-- Super Admin hierarchy and guarded initial bootstrap
create table if not exists public.admin_memberships (
  user_id uuid primary key references auth.users(id) on delete cascade,
  staff_role text not null check (staff_role in ('super_admin','admin','operator','supervisor')),
  is_active boolean not null default true,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.admin_audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid not null references auth.users(id),
  action text not null,
  target_user_id uuid references auth.users(id),
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.admin_memberships enable row level security;
alter table public.admin_audit_logs enable row level security;
drop policy if exists "staff read own membership" on public.admin_memberships;
create policy "staff read own membership" on public.admin_memberships for select to authenticated
using (user_id = (select auth.uid()));
drop policy if exists "super admin read memberships" on public.admin_memberships;
create policy "super admin read memberships" on public.admin_memberships for select to authenticated
using (exists (select 1 from public.admin_memberships m where m.user_id=(select auth.uid()) and m.staff_role='super_admin' and m.is_active));
drop policy if exists "super admin read audit logs" on public.admin_audit_logs;
create policy "super admin read audit logs" on public.admin_audit_logs for select to authenticated
using (exists (select 1 from public.admin_memberships m where m.user_id=(select auth.uid()) and m.staff_role='super_admin' and m.is_active));
revoke all on public.admin_memberships from anon, authenticated;
grant select on public.admin_memberships to authenticated;
revoke all on public.admin_audit_logs from anon, authenticated;
grant select on public.admin_audit_logs to authenticated;
create or replace function public.is_super_admin()
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.admin_memberships m where m.user_id=(select auth.uid()) and m.staff_role='super_admin' and m.is_active); $$;
create or replace function public.get_my_admin_membership()
returns table(staff_role text,is_active boolean) language sql stable security definer set search_path=''
as $$ select m.staff_role,m.is_active from public.admin_memberships m where m.user_id=(select auth.uid()) limit 1; $$;
create or replace function public.super_admin_manage_staff(p_user_id uuid,p_staff_role text,p_is_active boolean default true)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_old_role text;
begin
 if (select auth.uid()) is null or not public.is_super_admin() then raise exception 'Faqat Super Admin bu amalni bajarishi mumkin.'; end if;
 if p_user_id is null or p_user_id=(select auth.uid()) then raise exception 'O‘z akkauntingizni bu funksiya orqali o‘zgartira olmaysiz.'; end if;
 if p_staff_role not in ('admin','operator','supervisor') then raise exception 'Lavozim noto‘g‘ri.'; end if;
 if p_is_active is null then raise exception 'Faollik holati ko‘rsatilishi kerak.'; end if;
 if not exists(select 1 from public.profiles p where p.id=p_user_id) then raise exception 'Foydalanuvchi profili topilmadi.'; end if;
 select m.staff_role into v_old_role from public.admin_memberships m where m.user_id=p_user_id for update;
 if v_old_role='super_admin' then raise exception 'Super Admin akkauntini o‘zgartirish mumkin emas.'; end if;
 insert into public.admin_memberships(user_id,staff_role,is_active,created_by,updated_at)
 values(p_user_id,p_staff_role,p_is_active,(select auth.uid()),now())
 on conflict(user_id) do update set staff_role=excluded.staff_role,is_active=excluded.is_active,updated_at=now();
 update public.profiles set role=case when p_is_active then 'admin' else 'customer' end where id=p_user_id;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
 values((select auth.uid()),'staff_upsert',p_user_id,jsonb_build_object('role',p_staff_role,'active',p_is_active,'previous_role',v_old_role));
 return jsonb_build_object('success',true,'staff_role',p_staff_role,'is_active',p_is_active);
end; $$;
revoke all on function public.is_super_admin() from public,anon;
revoke all on function public.get_my_admin_membership() from public,anon;
revoke all on function public.super_admin_manage_staff(uuid,text,boolean) from public,anon;
grant execute on function public.is_super_admin() to authenticated;
grant execute on function public.get_my_admin_membership() to authenticated;
grant execute on function public.super_admin_manage_staff(uuid,text,boolean) to authenticated;
do $$
declare v_uid uuid; v_profiles integer; v_members integer;
begin
 select count(*) into v_profiles from public.profiles where role='admin';
 select count(*) into v_members from public.admin_memberships;
 select id into v_uid from public.profiles where role='admin' order by created_at asc limit 1;
 if v_profiles=1 and v_members=0 and v_uid is not null then
  insert into public.admin_memberships(user_id,staff_role,is_active,created_by) values(v_uid,'super_admin',true,v_uid);
  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values(v_uid,'initial_super_admin_bootstrap',v_uid,jsonb_build_object('method','guarded_single_admin_profile_bootstrap'));
 else raise exception 'Bootstrap xavfsizlik shartlari bajarilmadi; hech qanday Super Admin tayinlanmadi.';
 end if;
end $$;