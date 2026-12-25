-- Seed Uzbekistan's 14 top-level service areas.
-- Idempotent: safe to re-run; no existing region IDs or order references are replaced.
-- International destinations are intentionally not seeded in the domestic launch phase.

insert into public.service_regions (name_uz, name_ru, code, is_active)
values
  ('Andijon viloyati', 'Андижанская область', 'ANDIJAN', true),
  ('Buxoro viloyati', 'Бухарская область', 'BUKHARA', true),
  ('Farg‘ona viloyati', 'Ферганская область', 'FERGANA', true),
  ('Jizzax viloyati', 'Джизакская область', 'JIZZAKH', true),
  ('Namangan viloyati', 'Наманганская область', 'NAMANGAN', true),
  ('Navoiy viloyati', 'Навоийская область', 'NAVOIY', true),
  ('Qashqadaryo viloyati', 'Кашкадарьинская область', 'KASHKADARYA', true),
  ('Qoraqalpog‘iston Respublikasi', 'Республика Каракалпакстан', 'KARAKALPAKSTAN', true),
  ('Samarqand viloyati', 'Самаркандская область', 'SAMARKAND', true),
  ('Sirdaryo viloyati', 'Сырдарьинская область', 'SIRDARYA', true),
  ('Surxondaryo viloyati', 'Сурхандарьинская область', 'SURKHANDARYA', true),
  ('Toshkent viloyati', 'Ташкентская область', 'TASHKENT_REGION', true),
  ('Xorazm viloyati', 'Хорезмская область', 'KHOREZM', true),
  ('Toshkent shahri', 'город Ташкент', 'TASHKENT_CITY', true)
on conflict (code) do update
set name_uz = excluded.name_uz,
    name_ru = excluded.name_ru,
    is_active = true;
