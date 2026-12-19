create or replace function public.validate_service_city_active_region()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.is_active=true and not exists (
    select 1 from public.service_regions r where r.id=new.region_id and r.is_active=true
  ) then raise exception 'Faol shahar uchun faol xizmat hududi tanlanishi kerak.'; end if;
  return new;
end;
$$;
revoke all on function public.validate_service_city_active_region() from public,anon,authenticated;
drop trigger if exists service_city_validate_active_region on public.service_cities;
create trigger service_city_validate_active_region before insert or update of region_id,is_active
on public.service_cities for each row execute function public.validate_service_city_active_region();

create or replace function public.disable_cities_when_region_disabled()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if old.is_active=true and new.is_active=false then
    update public.service_cities set is_active=false where region_id=new.id and is_active=true;
  end if;
  return new;
end;
$$;
revoke all on function public.disable_cities_when_region_disabled() from public,anon,authenticated;
drop trigger if exists service_region_disable_child_cities on public.service_regions;
create trigger service_region_disable_child_cities after update of is_active on public.service_regions
for each row execute function public.disable_cities_when_region_disabled();

drop policy if exists cities_read_active_or_admin on public.service_cities;
create policy cities_read_active_or_admin on public.service_cities for select to authenticated
using ((is_active and exists (select 1 from public.service_regions r where r.id=service_cities.region_id and r.is_active=true))
  or (select public.is_admin()));
