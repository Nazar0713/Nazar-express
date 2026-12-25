# 6-bosqich — Bildirishnomalar va aloqa

## Hozirgi tizim

- Buyurtma yaratilganda Supabase trigger ro‘yxatdan o‘tgan barcha kuryerlarga, faol yoki nofaol bo‘lishidan qat’i nazar, ilova ichidagi bildirishnoma yozadi.
- Shu hodisada faol administratorlar, operatorlar va nazoratchilarga ham alohida administrator bildirishnomasi yoziladi.
- Mijozga kuryer biriktirilishi va buyurtma holati o‘zgarishi haqida bildirishnomalar yoziladi.
- Bildirishnomalar jadvali Supabase Realtime nashriga qo‘shilgan; ilova ochiq bo‘lganda yangi xabarlar yangilanadi.
- Ilova ichidagi Xabarlar sahifasi va navigatsiyadagi o‘qilmagan xabarlar soni mavjud.
- Yordam va aloqa bo‘limi orqali mijoz yoki kuryer murojaat yuboradi; faol administratorlar/operatorlar javob beradi.
- Murojaat xabarlari faqat murojaat egasi va faol xodimlarga RLS orqali ko‘rinadi. Xabarlar RPC orqali yuboriladi; mijoz boshqa foydalanuvchi nomidan xabar yubora olmaydi.
- Telegram admin xabarlari uchun alohida `telegram-admin-notify` Edge Function qo‘shildi. Mavjud `nazar-telegram-bot` funksiyasi almashtirilmaydi.

## Telegram ulash — secrets chatga yuborilmaydi

Supabase Edge Function secrets bo‘limida quyidagilarni o‘rnating:

- `TELEGRAM_BOT_TOKEN` — Telegram bot tokeni.
- `TELEGRAM_ADMIN_CHAT_IDS` — administrator chat ID larining vergul bilan ajratilgan ro‘yxati.
- `NAZAR_TELEGRAM_HOOK_SECRET` — kamida 32 belgili tasodifiy maxfiy qiymat.

Keyin `telegram-admin-notify` funksiyasini deploy qiling (`verify_jwt=false`, chunki funksiya alohida `x-nazar-hook-secret` sarlavhasini tekshiradi). Supabase Dashboard → Database → Webhooks bo‘limida `public.orders` jadvali uchun INSERT va UPDATE webhook yarating:

- URL: `https://gngzbkqmgmouelsvtjqo.supabase.co/functions/v1/telegram-admin-notify`
- Header: `x-nazar-hook-secret: <NAZAR_TELEGRAM_HOOK_SECRET qiymati>`
- Method: POST
- Body: Supabase Database Webhook standart JSON payload.

Telegram xabarida faqat buyurtma trek-kodi va holati bo‘ladi. Telefon, aniq manzil va GPS koordinatalari yuborilmaydi. Mavjud Telegram bot webhook'i o‘zgartirilmaydi.

## Push-bildirishnoma cheklovi

Hozirgi ilova ichidagi bildirishnoma va Realtime ilova ochiq turganda ishlaydi. Ilova yopiq yoki fonda bo‘lganda Android push-bildirishnomalari uchun Firebase Cloud Messaging (FCM), Android ilova identifikatori va server credentials kerak. Ular hozir repoda yoki tasdiqlangan konfiguratsiyada yo‘q; shu sababli FCM ishlayapti deb ko‘rsatilmaydi va hech qanday kalit taxminan yaratilmaydi.

## QA tekshiruvlari

1. Mijoz yangi buyurtma yaratadi — barcha ro‘yxatdan o‘tgan kuryerlarga va faol administratorlarga in-app bildirishnoma yoziladi.
2. Kuryer offline yoki tekshiruvda bo‘lsa ham bildirishnoma oladi.
3. Boshqa mijozning bildirishnomalari foydalanuvchiga ko‘rinmaydi.
4. Bitta bildirishnomani o‘qilgan qilish faqat o‘z yozuviga ta’sir qiladi.
5. Barcha xabarlarni o‘qilgan qilish boshqa foydalanuvchilarga ta’sir qilmaydi.
6. Realtime event kelganda ro‘yxat va o‘qilmagan badge yangilanadi; band paytda kelgan event keyin qayta yuklanadi.
7. Mijoz murojaat ochadi va xabar yuboradi.
8. Faol administrator/operator murojaatni ko‘radi va javob beradi.
9. Boshqa mijoz murojaat ID sini bilsa ham uni o‘qiy olmaydi yoki unga xabar yubora olmaydi.
10. Oddiy foydalanuvchi support xabarida sender_id ni soxtalashtira olmaydi.
11. Yopilgan murojaatga yangi xabar yuborish server tomonidan rad etiladi.
12. Mijozning xabari faol xodimlarga, xodim javobi esa faqat murojaat egasiga notification yaratadi.
13. Telegram webhook noto‘g‘ri yoki bo‘sh secret bilan 401 qaytaradi.
14. Telegram funksiyasi telefon, manzil va GPS ma’lumotlarini hech qachon xabarga qo‘shmaydi.
15. Telegram API qisman xato qaytarsa, funksiya 502 qaytaradi; loglar orqali kuzatish mumkin.
16. FCM credentials kiritilmaguncha fondagi push xabarnoma mavjud deb hisoblanmaydi.

## Deploy tartibi

Bu PR #22 (5-bosqich) ustiga qurilgan. Avval xavfsizlik va administrator PRlari (#18 → #19 → #21), keyin #22, so‘ng 6-bosqich migratsiyasi qo‘llanishi kerak. Production migratsiyasi va Edge Function deploy ushbu PR ichida bajarilmaydi.
