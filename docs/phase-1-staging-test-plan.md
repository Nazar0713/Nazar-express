# Nazar Express — staging sinov rejasi

Bu hujjat bajarishdan oldingi test ssenariylarini belgilaydi. Staging schema bo‘sh bo‘lgani sababli hozircha testlar bajarilmagan.

## Muhit xavfsizligi
- Kutilgan Supabase ref: `lmzadwexvlpwvgdovhmc`.
- Har qanday DB runner ish boshida project ref/hostni tekshirishi kerak.
- `gngzbkqmgmouelsvtjqo` (Production) aniqlansa, jarayon darhol to‘xtashi shart.
- Secret/service_role qiymatlari repo, log, test output yoki mobil buildga kiritilmaydi.

## DB tayyor bo‘lgach bajariladigan testlar

### Schema va migration
1. Bo‘sh staging DB uchun baseline schema to‘liq tiklanishi.
2. Migratsiyalar tartib bilan bir marta qo‘llanishi.
3. Takroriy qo‘llash yoki yarimta qo‘llash xavfsizligi.
4. Trigger, index, enum, FK va function signature tekshiruvi.
5. Rollback/restore amaliyoti staging snapshot orqali sinovdan o‘tishi.

### Role va maxfiylik
1. Anon foydalanuvchi buyurtma va kontaktlarni o‘qiy olmasligi.
2. Mijoz faqat o‘z buyurtmalarini va o‘ziga ruxsat etilgan kontaktlarni ko‘rishi.
3. Kuryer faqat o‘ziga biriktirilgan buyurtma kontaktlarini ko‘rishi.
4. Boshqa mijoz/kuryer telefon raqami oshkor bo‘lmasligi.
5. Oddiy foydalanuvchi admin RPC va privileged amallarni bajara olmasligi.
6. SECURITY DEFINER funksiyalari aniq search_path va minimal EXECUTE grant bilan ishlashi.

### Buyurtma va yetkazish
1. Mijoz buyurtma yaratadi; noto‘g‘ri/bo‘sh maydonlar rad etiladi.
2. Server narxni o‘zi hisoblaydi; mijoz yuborgan summa ishonchli deb olinmaydi.
3. Ikki kuryer bir buyurtmani parallel qabul qilsa, faqat bittasi yutadi.
4. Faqat tasdiqlangan/aktiv kuryer statusni o‘zgartira oladi.
5. Ruxsat etilgan status tartibi buzilmasligi.
6. 4 raqamli kod noto‘g‘ri bo‘lsa urinish sanaladi; limitdan keyin bloklanadi.
7. Kod muddati tugagan, ishlatilgan yoki boshqa buyurtmaga tegishli bo‘lsa rad etiladi.
8. To‘g‘ri kod bilan buyurtma faqat bir marta yakunlanadi.

### Naqd to‘lov
1. Buyurtma qiymati serverdan olinadi.
2. Kuryer naqd pulni yig‘ganini qayd qiladi.
3. Kassa/administrator qabul qilganini qayd qiladi.
4. Bir xil to‘lovni takror yuborish dublikat yaratmaydi.
5. Bekor qilish, qaytarish va farq/qarzdorlik audit logga yoziladi.

## Qabul mezoni
- Har bir testda expected va actual natija saqlanadi.
- P0 xavfsizlik testlaridan biri yiqilsa, bosqich muvaffaqiyatli deb belgilanmaydi.
- CI analyze/test/build dalillari PR’da biriktiriladi.
- Real Android UAT alohida bosqichda bajariladi.
