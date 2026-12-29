-- Phase 5: route-based tariffs and the initial nationwide service-area catalog.
-- Prices are intentionally NOT seeded: an administrator must enter approved business prices.

alter table public.tariffs
  add column if not exists origin_region_id uuid references public.service_regions(id) on delete restrict,
  add column if not exists origin_city_id uuid references public.service_cities(id) on delete restrict,
  add column if not exists destination_region_id uuid references public.service_regions(id) on delete restrict;

alter table public.orders
  add column if not exists tariff_id uuid references public.tariffs(id) on delete set null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.tariffs'::regclass
      and conname = 'tariffs_route_fields_complete'
  ) then
    alter table public.tariffs
      add constraint tariffs_route_fields_complete
      check (
        (origin_region_id is null and origin_city_id is null and destination_region_id is null)
        or
        (origin_region_id is not null and origin_city_id is not null and destination_region_id is not null)
      );
  end if;
end
$$;

create unique index if not exists tariffs_origin_city_destination_region_uidx
  on public.tariffs (origin_city_id, destination_region_id)
  where origin_city_id is not null and destination_region_id is not null;

create index if not exists tariffs_active_route_lookup_idx
  on public.tariffs (origin_city_id, destination_region_id)
  where is_active = true and origin_city_id is not null and destination_region_id is not null;

create index if not exists orders_tariff_id_idx
  on public.orders (tariff_id)
  where tariff_id is not null;

create or replace function public.validate_tariff_route()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.origin_city_id is null and new.origin_region_id is null and new.destination_region_id is null then
    return new; -- preserve legacy, route-independent tariffs
  end if;

  if not exists (
    select 1
    from public.service_cities c
    where c.id = new.origin_city_id
      and c.region_id = new.origin_region_id
  ) then
    raise exception 'Boshlang‘ich shahar tanlangan hududga tegishli emas';
  end if;

  if not exists (
    select 1 from public.service_regions r where r.id = new.destination_region_id
  ) then
    raise exception 'Yetkazish hududi topilmadi';
  end if;

  return new;
end;
$$;

drop trigger if exists tariffs_validate_route on public.tariffs;
create trigger tariffs_validate_route
before insert or update of origin_region_id, origin_city_id, destination_region_id
on public.tariffs
for each row execute function public.validate_tariff_route();

-- The 14 top-level service areas are seeded from the current official
-- administrative structure. All are selectable, but no route is bookable
-- until an administrator activates a tariff for it.
insert into public.service_regions (name_uz, name_ru, code, is_active)
values
  ('Qoraqalpog‘iston Respublikasi', 'Республика Каракалпакстан', 'KR', true),
  ('Andijon viloyati', 'Андижанская область', 'AN', true),
  ('Buxoro viloyati', 'Бухарская область', 'BU', true),
  ('Jizzax viloyati', 'Джизакская область', 'JI', true),
  ('Qashqadaryo viloyati', 'Кашкадарьинская область', 'QA', true),
  ('Navoiy viloyati', 'Навоийская область', 'NV', true),
  ('Namangan viloyati', 'Наманганская область', 'NM', true),
  ('Samarqand viloyati', 'Самаркандская область', 'SA', true),
  ('Surxondaryo viloyati', 'Сурхандарьинская область', 'SU', true),
  ('Sirdaryo viloyati', 'Сырдарьинская область', 'SI', true),
  ('Toshkent viloyati', 'Ташкентская область', 'TO', true),
  ('Farg‘ona viloyati', 'Ферганская область', 'FA', true),
  ('Xorazm viloyati', 'Хорезмская область', 'XO', true),
  ('Toshkent shahri', 'город Ташкент', 'TK', true)
on conflict (code) do update
set name_uz = excluded.name_uz,
    name_ru = excluded.name_ru;

insert into public.service_cities (region_id, name_uz, name_ru, is_active)
select r.id, 'Qarshi shahri', 'город Карши', true
from public.service_regions r
where r.code = 'QA'
  and not exists (
    select 1 from public.service_cities c
    where c.region_id = r.id and lower(c.name_uz) = lower('Qarshi shahri')
  );

create or replace function public.quote_delivery_price(
  p_origin_city_id uuid,
  p_destination_region_id uuid,
  p_weight_grams integer
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_origin_region_id uuid;
  v_tariff_id uuid;
  v_base_price integer;
  v_included_weight integer;
  v_extra_kg_price integer;
  v_extra_kg integer;
  v_total bigint;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;
  if p_weight_grams is null or p_weight_grams < 1 or p_weight_grams > 100000 then
    raise exception 'Jo‘natma og‘irligi 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;

  select c.region_id into v_origin_region_id
  from public.service_cities c
  join public.service_regions r on r.id = c.region_id and r.is_active
  where c.id = p_origin_city_id and c.is_active;

  if v_origin_region_id is null then
    raise exception 'Jo‘natish shahri hozir xizmatda emas';
  end if;

  if not exists (
    select 1 from public.service_regions r
    where r.id = p_destination_region_id and r.is_active
  ) then
    raise exception 'Tanlangan yetkazish hududi hozir xizmatda emas';
  end if;

  select t.id, t.base_price_uzs, t.included_weight_grams, t.extra_kg_price_uzs
    into v_tariff_id, v_base_price, v_included_weight, v_extra_kg_price
  from public.tariffs t
  where t.is_active
    and t.origin_city_id = p_origin_city_id
    and t.origin_region_id = v_origin_region_id
    and t.destination_region_id = p_destination_region_id
  order by t.created_at desc
  limit 1;

  if v_tariff_id is null then
    raise exception 'Bu yo‘nalish uchun faol tarif hali belgilanmagan';
  end if;

  v_extra_kg := case
    when p_weight_grams > v_included_weight
      then (p_weight_grams - v_included_weight + 999) / 1000
    else 0
  end;
  v_total := v_base_price::bigint + (v_extra_kg_price::bigint * v_extra_kg::bigint);

  if v_total > 2147483647 then
    raise exception 'Hisoblangan narx ruxsat etilgan chegaradan oshdi';
  end if;

  return pg_catalog.jsonb_build_object(
    'tariff_id', v_tariff_id,
    'base_price_uzs', v_base_price,
    'included_weight_grams', v_included_weight,
    'extra_kg', v_extra_kg,
    'extra_kg_price_uzs', v_extra_kg_price,
    'price_uzs', v_total::integer
  );
end;
$$;

revoke all on function public.quote_delivery_price(uuid, uuid, integer) from public, anon;
grant execute on function public.quote_delivery_price(uuid, uuid, integer) to authenticated;

drop function if exists public.create_order(text, text, text, text, text, text, text, integer);

create function public.create_order(
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text,
  p_weight_grams integer default null,
  p_pickup_region_id uuid default null,
  p_pickup_city_id uuid default null,
  p_destination_region_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_order_id uuid;
  v_tracking_code text;
  v_origin_region_id uuid;
  v_tariff_id uuid;
  v_base_price integer;
  v_included_weight integer;
  v_extra_kg_price integer;
  v_extra_kg integer;
  v_total bigint;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid) then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;
  if public.is_admin() then
    raise exception 'Administrator akkaunti orqali mijoz buyurtmasi yaratib bo‘lmaydi';
  end if;
  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description, ''))) not between 2 and 500
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name, ''))) not between 2 and 100
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name, ''))) not between 2 and 100
     or pg_catalog.length(v_sender_digits) not between 9 and 15
     or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
    raise exception 'Buyurtma ma’lumotlarini tekshiring: manzil, ism va telefon raqamlari to‘liq bo‘lishi kerak';
  end if;
  if p_weight_grams is null or p_weight_grams < 1 or p_weight_grams > 100000 then
    raise exception 'Jo‘natma og‘irligi 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;

  select c.region_id into v_origin_region_id
  from public.service_cities c
  join public.service_regions r on r.id = c.region_id and r.is_active
  where c.id = p_pickup_city_id and c.is_active;

  if v_origin_region_id is null or v_origin_region_id <> p_pickup_region_id then
    raise exception 'Jo‘natish manzili uchun faol shahar va hududni tanlang';
  end if;
  if not exists (
    select 1 from public.service_regions r
    where r.id = p_destination_region_id and r.is_active
  ) then
    raise exception 'Yetkazish hududi hozir xizmatda emas';
  end if;

  select t.id, t.base_price_uzs, t.included_weight_grams, t.extra_kg_price_uzs
    into v_tariff_id, v_base_price, v_included_weight, v_extra_kg_price
  from public.tariffs t
  where t.is_active
    and t.origin_city_id = p_pickup_city_id
    and t.origin_region_id = v_origin_region_id
    and t.destination_region_id = p_destination_region_id
  order by t.created_at desc
  limit 1;

  if v_tariff_id is null then
    raise exception 'Bu yo‘nalish uchun faol tarif hali belgilanmagan';
  end if;

  v_extra_kg := case
    when p_weight_grams > v_included_weight
      then (p_weight_grams - v_included_weight + 999) / 1000
    else 0
  end;
  v_total := v_base_price::bigint + (v_extra_kg_price::bigint * v_extra_kg::bigint);
  if v_total > 2147483647 then
    raise exception 'Hisoblangan narx ruxsat etilgan chegaradan oshdi';
  end if;

  insert into public.orders (
    customer_id, pickup_region_id, pickup_city_id, destination_region_id,
    pickup_address, destination_address, parcel_description, weight_grams,
    tariff_id, price_uzs
  )
  values (
    v_uid, p_pickup_region_id, p_pickup_city_id, p_destination_region_id,
    pg_catalog.btrim(p_pickup_address), pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description), p_weight_grams,
    v_tariff_id, v_total::integer
  )
  returning id, tracking_code into v_order_id, v_tracking_code;

  insert into public.order_contacts (order_id, sender_name, sender_phone, recipient_name, recipient_phone)
  values (v_order_id, pg_catalog.btrim(p_sender_name), pg_catalog.btrim(p_sender_phone),
          pg_catalog.btrim(p_recipient_name), pg_catalog.btrim(p_recipient_phone));

  return pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'tracking_code', v_tracking_code,
    'tariff_id', v_tariff_id,
    'price_uzs', v_total::integer
  );
end;
$$;

revoke all on function public.create_order(text, text, text, text, text, text, text, integer, uuid, uuid, uuid)
  from public, anon;
grant execute on function public.create_order(text, text, text, text, text, text, text, integer, uuid, uuid, uuid)
  to authenticated;
