# Nazar Express — schema talablar xaritasi (audit draft)

Sana: 2026-12-28
Holat: faqat hujjat; SQL emas; stagingga qo‘llash uchun ruxsat emas.

## Maqsad
Mobil ilova va mavjud migratsiyalarda bevosita ko‘rinadigan jadval/ustun talablarini bir joyga yig‘ish. Bu hujjat to‘liq DDL yoki tasdiqlangan yakuniy sxema o‘rnini bosmaydi.

## Mobil ilovadan aniqlangan maydonlar

| Jadval | Kodda o‘qiladigan ustunlar | Yozish/foydalanish dalili | Eslatma |
|---|---|---|---|
| profiles | id, role, courier_enabled | joriy foydalanuvchi profili va rol tekshiruvi | Migratsiyalar qo‘shimcha maydonlarni talab qiladi; to‘liq profil sxemasi noma’lum |
| orders | id, tracking_code, customer_id, courier_id, pickup_address, destination_address, parcel_description, status, created_at, price_uzs, weight_grams | buyurtma ro‘yxati, admin ko‘rinishi; create_order RPC | FK, enum, default va nullability to‘liq aniqlanmagan |
| order_contacts | order_id, sender_name, sender_phone, recipient_name, recipient_phone | kontaktlarni RPC yoki maxsus query orqali olish | Telefon maxfiyligi RLS/RPC bilan tekshirilishi shart |
| order_events | order_id, status, note, created_at | buyurtma tarixi | actor_id migratsiyalarda ishlatiladi |
| notifications | id, order_id, title, body, is_read, created_at | xabarlarni ko‘rish va o‘qilgan deb belgilash | owner/user FK maydoni client querydan aniqlanmadi |
| service_regions | id, name_uz, name_ru, code, is_active | admin hududlarni ko‘radi/tahrirlaydi | RLS alohida tasdiq talab qiladi |
| service_cities | id, region_id, name_uz, name_ru, is_active | admin shahar/tumanlarni ko‘radi/tahrirlaydi | FK service_regions(region_id) taxmin qilinmaydi; migratsiya bilan tekshirish kerak |
| tariffs | id, name, route_type, base_price_uzs, included_weight_grams, extra_kg_price_uzs, is_active | admin tariflarni ko‘radi/tahrirlaydi | Narx hisoblash RPC/trigger oqimi hali tasdiqlanmagan |

## Migratsiyalardan qo‘shimcha talablar
- `orders`: `deleted_at`, `deleted_by` maydonlari keyingi migratsiyada qo‘shiladi.
- `delivery_codes`: `order_id`, `code_hash`, `expires_at`, `attempts`, `consumed_at` ishlatiladi.
- `order_events`: `actor_id` ishlatiladi.
- `admin_memberships`: `user_id`, `staff_role`, `is_active` va profil bilan bog‘liqlik.
- `admin_audit_logs`: admin harakatlari auditi uchun alohida jadval.
- `service_cities` va `tariffs` migratsiyalarda ishlatiladi, lekin ularning to‘liq CREATE TABLE manbasi repo ichida aniqlanmadi.

## Muhim noma’lumlar — DDL yozishdan oldin hal qilinadi
1. Har bir jadvalning to‘liq ustunlari, turlari, defaultlari, NOT NULL va CHECK cheklovlari.
2. Enum qiymatlari: app_role, order_status va route_type.
3. Barcha PK/FK/UNIQUE/index bog‘lanishlari.
4. Auth foydalanuvchisi yaratilganda profiles yaratadigan trigger va uning funksiyasi.
5. RLS policy’larning yakuniy to‘plami va GRANT’lar.
6. Buyurtma narxini hisoblash, naqd pulni yig‘ish/topshirish/qaytarish ledger’i.
7. Delivery code formati va rate-limit: hozirgi migratsiyalar 8 hex belgini ko‘rsatadi; 4 raqamli kod talabi bilan farq qiladi.
8. Supabase staging’dan read-only schema export olinmaguncha, mavjud tarixiy sxema bilan moslik noma’lum.

## Qaror
- Bu fayl faqat audit hujjati.
- SQL migratsiya yozilmagan va qo‘llanmagan.
- Staging, Production, main, RLS va grantlar o‘zgartirilmagan.
- Keyingi bosqich: mavjud staging schema bo‘shligi sababli, DDL loyihasini faqat barcha talablar va xavfsizlik qoidalari tasdiqlangandan keyin alohida tayyorlash.
