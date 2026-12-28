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
