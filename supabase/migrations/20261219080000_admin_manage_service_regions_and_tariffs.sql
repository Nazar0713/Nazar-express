-- Admin-only writes for service regions and tariffs.
alter table public.service_regions enable row level security;
alter table public.tariffs enable row level security;

drop policy if exists service_regions_admin_manage on public.service_regions;
create policy service_regions_admin_manage
  on public.service_regions for all
  to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists tariffs_admin_manage on public.tariffs;
create policy tariffs_admin_manage
  on public.tariffs for all
  to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

grant insert, update, delete on public.service_regions, public.tariffs to authenticated;
