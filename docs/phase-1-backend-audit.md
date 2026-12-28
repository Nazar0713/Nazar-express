# Nazar Express — 1-bosqich backend auditi

Sana: 2026-12-28
Holat: audit hujjati; migratsiyalar qo‘llanmagan.

## Chegaralar
- Ish branchi: `backend/phase-1-staging-audit`.
- Maqsadli Supabase: `nazar_express_staging` (`lmzadwexvlpwvgdovhmc`).
- Production va `main` o‘zgartirilmaydi.
- Jadval, RLS policy, grant yoki function huquqlarini o‘zgartirish alohida tasdiqsiz bajarilmaydi.
- PR merge qilinmaydi.

## Tekshiruv natijalari

### Repo
- `supabase/migrations` ichida ko‘plab migratsiyalar bor.
- Boshlang‘ich sxemani (profiles, orders, order_contacts, delivery_codes va boshqalar) to‘liq yaratadigan baseline migration ushbu auditda aniqlanmadi.
- `20261221150000` prefiksi bilan ikkita migratsiya mavjud: `restrict_direct_order_inserts` va `super_admin_order_history_soft_delete`. Bir xil timestamp tartibga solish vositalarida noaniqlik tug‘dirishi mumkin; fayl nomlari va dependency tekshirilishi kerak.
- Bir nechta migratsiya `create_order`, `advance_delivery_status` va delivery confirmation oqimini qayta belgilaydi. Ketma-ketlik semantik jihatdan tekshirilishi shart.
- SQL diagnostika fayllari mavjud: schema inspection, contact privacy assertions va verified phone sync assertions.

### Staging Supabase — faqat o‘qish
- Project ref: `lmzadwexvlpwvgdovhmc`.
- Holat: ACTIVE_HEALTHY.
- `public` schema jadvallari: 0.
- Migratsiya tarixidagi yozuvlar: 0.
- Edge Functions: 0.
- Demak, hozirgi staging bazada mavjud ilova SQL oqimini ishga tushirish uchun bazaviy sxema hali yo‘q. Migratsiyalarni ko‘r-ko‘rona qo‘llash mumkin emas.

### Security Advisor
- `public.rls_auto_enable()`: SECURITY DEFINER; anon va authenticated bajarishi mumkin. Bu ortiqcha huquq xavfi. Hozircha o‘zgartirilmadi.
- Leaked password protection o‘chiq.
- Bu ikki topilma uchun alohida tuzatish taklifi va alohida ruxsat kerak.

### Biznes oqimi
- `create_order` server funksiyasi mavjud.
- `accept_order` atomik qabul qilish uchun yozilgan.
- Delivery code oqimi 8 ta hex belgi ishlatadi, talab qilingan 4 raqam emas.
- Kod urinishlari 5 bilan cheklangan va 48 soat amal qiladi; 4 raqamli kodga o‘tganda brute-force himoyasi qayta baholanishi kerak.
- Serverda tarif hisoblash va naqd pulni yig‘ish/qaytarish/qarzdorlik ledger'i ushbu auditda tasdiqlanmadi.

## P0 / P1 / P2

### P0 — staging’da test boshlashdan oldin
1. To‘liq baseline schema/migration manbasini aniqlash.
2. Migratsiyalar dependency xaritasini tuzish va bir xil timestamp muammosini hal qilish rejasini tayyorlash.
3. `rls_auto_enable()` bo‘yicha minimal huquq tuzatishini tayyorlash; qo‘llashdan oldin alohida rozilik olish.
4. 4 raqamli kod uchun xavfsizlik dizaynini kelishish.
5. Production ref blokirovkasi va staging-only migration runner tekshiruvi.

### P1 — MVP biznes oqimi
1. Buyurtma narxini serverda tarif/masofa/vazn qoidalari bilan hisoblash.
2. Naqd to‘lov holati: kutilmoqda, kuryer yig‘di, kassaga topshirildi, farq/qarzdorlik.
3. Kuryer buyurtma qabul qilish va status transition regressiya testlari.
4. Mijoz/kuryer/staff RLS va telefon maxfiyligi testlari.

### P2 — keyingi ishlar
1. SMS, push, jonli GPS va onlayn to‘lov (1-versiyadan tashqari).
2. Kengaytirilgan hisobotlar va monitoring.

## Hozir bajarilmagan ishlar
- Hech qanday migration qo‘llanmagan.
- Hech qanday jadval, RLS policy, grant yoki function o‘zgartirilmagan.
- Production va main o‘zgartirilmagan.
- PR merge qilinmagan.


## Qo‘shimcha SQL bog‘liqlik tekshiruvi

### Boshlang‘ich sxema bo‘yicha xulosa
Repo ichidagi barcha `supabase/migrations/*.sql` nomlari ko‘rib chiqildi va asosiy migratsiyalar mazmuni tekshirildi. `profiles`, `orders`, `order_contacts`, `delivery_codes`, `notifications`, `order_events`, `service_regions` va `tariffs` jadvallarini to‘liq yaratadigan baseline fayl topilmadi. Admin migratsiyasi `admin_memberships` va `admin_audit_logs` jadvallarini yaratadi, lekin u ham `profiles` mavjudligini talab qiladi. Shuning uchun hozirgi migration katalogi yangi bo‘sh Supabase loyihasini mustaqil ko‘tarishga yetarli emas.

### Aniqlangan ketma-ketlik va mantiq xavflari
1. `20261219022116_enable_order_rls_and_realtime.sql` uchta RLS policy yaratadi; keyingi `20261219022154_remove_duplicate_order_read_policies.sql` ularni o‘chiradi va avvaldan mavjud canonical policy'larga tayanadi. Canonical policy'larni yaratgan migration katalogda ko‘rinmadi. Baseline bo‘lmasa, RLS o‘qish yo‘llari yo‘qolishi mumkin.
2. `20261220100000_temporarily_disable_delivery_confirmation_codes.sql` kod orqali topshirishni vaqtincha o‘chiradi; `20261221120000_restore_secure_delivery_confirmation.sql` uni qaytaradi. Yakuniy holatni tekshirish uchun ikkalasini tarixiy tartibda ko‘rish kerak; faqat oxirgi faylni ajratib ishlatish to‘g‘ri emas.
3. `20261218215302_secure_receiver_delivery_confirmation.sql` va keyingi migratsiyalar delivery code formatini 8 ta hex belgiga bog‘laydi. 4 raqamga o‘tish alohida migration, rate-limit/lockout dizayni va testlarni talab qiladi.
4. `20261219075713_admin_manage_service_regions_and_tariffs.sql` `service_regions` va `tariffs` jadvallarini oldindan talab qiladi; ularni yaratadigan baseline bu katalogda topilmadi.
5. `20261219022154` kabi policy cleanup migratsiyalarini canonical policy ta’rifi aniqlanmaguncha qo‘llash xavfli.
6. Ikki migration fayli bir xil timestamp prefiksiga ega: `20261221150000_restrict_direct_order_inserts.sql` va `20261221150000_super_admin_order_history_soft_delete.sql`; migration runner ularni qanday tartiblashi aniqlanishi kerak.

### Tavsiya etilgan xavfsiz yo‘l
- Supabase staging schema export yoki tarixiy commitlardan baseline DDL manbasini topish.
- Har bir migration uchun depends-on jadvali va final object inventory tuzish.
- Bo‘sh, ajratilgan disposable test DB’da migration chain'ni dry-run qilish.
- Faqat dry-run muvaffaqiyatli va baseline tasdiqlangandan keyin staging schema yaratish bo‘yicha alohida ruxsat so‘rash.
- RLS, grant va jadval o‘zgarishlari uchun alohida tasdiq olinmaguncha SQL yozuv amallarini bajarmaslik.

### Qayd etilgan SQL oqimi (taxminiy bog‘liqlik)
- Auth/profile bootstrap va core tables — migration katalogida yetishmaydi.
- Core tables mavjud bo‘lgach: order RLS/realtime → courier registration/availability → order acceptance → delivery status/code → admin/service regions/tariffs → staff hierarchy/audit → customer cancel/profile update → notifications → contact phone privacy/auth phone sync.
- Bu tartib yakuniy migration plan emas; to‘liq dependency graph va schema baseline topilmaguncha staging’da qo‘llanmaydi.


## 2026-12-28 qo‘shimcha chuqur tekshiruv
- Migratsiya katalogidagi asosiy SQL fayllar ketma-ket o‘qildi; baseline DDL yo‘qligi tasdiqlandi.
- RLS ketma-ketligi xavfi: `20261219022116` policies yaratadi, `20261219022154` esa ularni drop qiladi va canonical policies avvaldan bor deb hisoblaydi. Canonical policies yaratiladigan migration topilmadi.
- Delivery confirmation vaqtincha o‘chirilgan migration (`20261220100000`) va qayta tiklangan migration (`20261221120000`) birga ko‘rilishi shart.
- Service regions/tariffs va service_cities uchun policy/funksiyalar jadvallarni oldindan talab qiladi; ularning to‘liq create-table manbasi yo‘q.
- Admin staff hierarchy migration ichida profiles jadvaliga bog‘liqlik bor; core profile schema yetishmaydi.
- SQL fayllarida naqd pul ledger'i va server-side tariff calculation uchun to‘liq jadval/RPC oqimi topilmadi.
- Shu topilmalar asosida migration apply bosqichi bloklandi; faqat hujjat va read-only audit davom ettiriladi.


## 2026-12-28 — RLS event trigger huquqlarini chuqur tekshirish
Staging (lmzadwexvlpwvgdovhmc) bazasida faqat katalog ma'lumotlari o'qildi:
- ensure_rls event trigger mavjud; event: ddl_command_end; holati: enabled (O).
- Trigger public.rls_auto_enable() SECURITY DEFINER funksiyasini chaqiradi; egasi postgres.
- Funksiya public sxemasida CREATE TABLE / CREATE TABLE AS / SELECT INTO orqali yaratilgan jadvallarga avtomatik RLS yoqishga urinadi.
- Funksiya ACL natijasida PUBLIC, anon, authenticated va service_role uchun EXECUTE ko'rsatilgan. Event trigger funksiyasini bevosita oddiy mijoz chaqirishi odatiy yo'l bo'lmasa ham, bu ortiqcha va keraksiz grant hisoblanadi.
- Funksiya search_path = pg_catalog, pg_temp bilan cheklangan; bu ijobiy himoya.
- Event trigger egasi va SECURITY DEFINER egasi postgres.

### Tavsiya — hozircha qo'llanmagan
1. Avval event triggerning real vazifasi va Supabase platforma talablariga ta'siri staging hujjatlarida tasdiqlansin.
2. Agar funksiyaning bevosita client EXECUTE huquqi kerak bo'lmasa, PUBLIC, anon, authenticated dan EXECUTE olib tashlash; faqat zarur servis rolida qoldirish masalasi ko'rib chiqilsin.
3. Event trigger mexanizmini o'zgartirmasdan oldin disposable test bazada jadval yaratish, RLS avtomatik yoqilishi va migratsiya bajarilishini sinash.
4. Bu RLS/grant o'zgarishi bo'lgani uchun foydalanuvchining alohida yozma tasdig'isiz bajarilmaydi.

**Holat:** faqat SELECT orqali tekshirildi. Hech qanday GRANT/REVOKE, ALTER FUNCTION, DROP/CREATE TRIGGER bajarilmadi.
