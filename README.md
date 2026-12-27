
# Nazar Express

O‘zbekiston bo‘ylab kuryerlik xizmatini tashkil qilish uchun platforma.

## Birinchi versiya (MVP)

- Mijozlarni ro‘yxatdan o‘tkazish
- Yetkazib berish buyurtmasini yaratish
- Kuryerlarni ro‘yxatdan o‘tkazish
- Buyurtmalarni kuryerlarga biriktirish
- Buyurtma holatini kuzatish
- Buyurtmani maxsus kod orqali yakunlash

## Texnologiyalar

- Frontend: Flutter / Android
- Backend: Supabase
- Ma’lumotlar bazasi: Supabase PostgreSQL + RLS
- CI: GitHub Actions
- Brend rangi: to‘q yashil `#0B3D2E`, och yashil yordamchi ranglar va oq interfeys

## Loyiha maqsadi

Dastlab ishlaydigan kichik versiyani yaratish va keyinchalik uni rivojlantirish.

## Muhit sozlamalari

- Flutter build uchun `SUPABASE_URL` va `SUPABASE_PUBLISHABLE_KEY` qiymatlarini
  build-time `--dart-define` orqali bering; service-role kalitini mobil ilovaga
  hech qachon joylamang.
- Mijoz va kuryer kirishida telefon OTP asosiy usul. Ishlashi uchun Supabase
  Auth’da Phone provider va SMS provayderi sozlangan bo‘lishi kerak. Email/parol
  mavjud akkauntlarga mos zaxira kirish usuli sifatida qoldirilgan.
- Staging maxfiylik tekshiruvi GitHub Actions’dagi `staging` Environment ichida
  `STAGING_DB_URL` secretini talab qiladi. Workflow faqat tasdiqlangan staging
  Supabase project ref’iga ruxsat beradi; production migratsiyasi bu workflow
  orqali bajarilmaydi.
