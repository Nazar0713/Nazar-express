# Nazar Express — Android ilovalar arxitekturasi

## Maqsad

Nazar Express faqat Android mobil ilovalardan iborat bo‘ladi. Mijoz, kuryer va administrator uchun alohida APK chiqariladi. Uchala ilova bitta mavjud Supabase loyihasidan foydalanadi.

## Ilovalar

| Ilova | Android package ID | Ilova roli |
|---|---|---|
| Nazar Express Customer | `com.example.nazar_express_mobile` | `APP_ROLE=customer` |
| Nazar Express Courier | `com.example.nazar_express_courier` | `APP_ROLE=courier` |
| Nazar Express Admin | `com.example.nazar_express_admin` | `APP_ROLE=admin` |

Customer package ID mavjud mijoz ilovasining yangilanishi bilan moslikni saqlash uchun o‘zgartirilmagan. Kuryer va admin alohida Android ilova sifatida o‘rnatiladi.

## Kirish va rol nazorati

- Customer ilovasi Supabase profilida administrator rolini aniqlasa, kirishni rad etadi.
- Courier ilovasi kuryer profili yoki `courier_enabled` huquqi bo‘lmaguncha kuryer kabinetini ochmaydi.
- Yangi kuryer Courier ilovasining o‘zida ism, telefon va shahar ma’lumotlarini kiritib ro‘yxatdan o‘tadi.
- Admin ilovasi faqat faol `admin_memberships` yozuvi va ruxsat etilgan staff roli mavjud bo‘lsa ochiladi.
- Ilova ichidagi tekshiruv RLS va serverdagi ruxsatlarni almashtirmaydi. Supabase RLS yakuniy xavfsizlik chegarasi bo‘lib qoladi.

## Texnologiya va dizayn

- Flutter — Android ilovalar.
- Supabase — yagona mavjud backend.
- Asosiy rang: `#1A73E8`; oq va to‘q navy ranglar.
- Kunduzgi va tungi rejim saqlanadi.
- Asosiy interfeys tili — o‘zbekcha. Ruscha va inglizcha tarjimalar keyingi alohida ish bosqichi.
- Xizmat hududi: Qarshidan butun O‘zbekiston bo‘ylab posilka yetkazib berish.

## Build

GitHub Actions `.github/workflows/build-apk.yml` workflow'i uchta alohida APK chiqaradi:
- `nazar-express-customer-apk`
- `nazar-express-courier-apk`
- `nazar-express-admin-apk`

Android platforma fayllari build vaqtida Flutter orqali yaratiladi; ular hozircha repository ichida saqlanmaydi.

## Cheklov va xavfsizlik

- Bu branchdagi ishlar faqat `test/migration-replay-rls-audit` branchida bajariladi.
- `main`, staging va production branchlariga push yoki merge qilinmaydi.
- Supabase bazasi, migration holati va server sozlamalari bu ish doirasida o‘zgartirilmaydi.
- GitHub Actions build muvaffaqiyati haqiqiy Android qurilmadagi to‘liq sinov o‘rnini bosmaydi.
