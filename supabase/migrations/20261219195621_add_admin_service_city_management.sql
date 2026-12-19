grant insert, update, delete on public.service_cities to authenticated;

drop policy if exists service_cities_admin_insert on public.service_cities;
drop policy if exists service_cities_admin_update on public.service_cities;
drop policy if exists service_cities_admin_delete on public.service_cities;

create policy service_cities_admin_insert on public.service_cities
for insert to authenticated
with check (public.has_staff_role(array['super_admin','admin']::text[]));

create policy service_cities_admin_update on public.service_cities
for update to authenticated
using (public.has_staff_role(array['super_admin','admin']::text[]))
with check (public.has_staff_role(array['super_admin','admin']::text[]));

create policy service_cities_admin_delete on public.service_cities
for delete to authenticated
using (public.has_staff_role(array['super_admin','admin']::text[]));

drop trigger if exists service_cities_admin_audit on public.service_cities;
create trigger service_cities_admin_audit after insert or update or delete on public.service_cities
for each row execute function public.audit_admin_catalog_change();
