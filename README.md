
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

- Frontend: keyingi bosqichda tanlanadi
- Backend: keyingi bosqichda tanlanadi
- Ma’lumotlar bazasi: keyingi bosqichda tanlanadi

## Loyiha maqsadi

Dastlab ishlaydigan kichik versiyani yaratish va keyinchalik uni rivojlantirish.

## Staging tekshiruvi

GitHub Actions’dagi staging maxfiylik tekshiruvi qo‘lda ishga tushiriladi va
GitHub `staging` Environment ichidagi `STAGING_DB_URL` secretini talab qiladi.
Workflow ulanish manzilini tasdiqlangan staging Supabase project ref’i bilan
solishtiradi va production bazasiga yo‘naltirishga ruxsat bermaydi.
