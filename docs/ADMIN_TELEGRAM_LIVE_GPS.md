# Admin, Telegram va jonli GPS — tayyorlash rejasi

## Holat
- Admin: mavjud Flutter AdminPage va Supabase rollari saqlanadi. Hozirgi panelni qayta yozish emas, rol bo‘yicha sinov va bo‘sh xizmat katalogini sozlash kerak.
- GPS: `supabase/migrations/20261225000100_order_scoped_courier_gps.sql` yangi, faqat faol buyurtmaga tegishli koordinatani saqlaydi. Kuryer faqat o‘ziga biriktirilgan faol buyurtma uchun RPC chaqira oladi. Mijoz faqat o‘zining faol buyurtmasi joylashuvini, staff esa vakolati bo‘lsa ko‘radi. Yakunlangan/bekor qilingan buyurtma uchun yangi koordinata qabul qilinmaydi.
- Telegram: `supabase/functions/telegram-notify/index.ts` token va admin chat ID larini secrets orqali oladi. Ruxsatli eventlar: new_order, order_accepted, order_status_changed, courier_review. Telefon, aniq manzil va GPS koordinatalari xabarga qo‘shilmaydi.

## Ulanishdan oldingi talablar
1. GPS migrationni avval staging/dev bazada qo‘llash, RLS testlarini bajarish, keyin production uchun alohida tasdiqlash.
2. Telegram Edge Function deploy qilingach secrets qo‘shish: TELEGRAM_BOT_TOKEN, TELEGRAM_ADMIN_CHAT_IDS (vergul bilan ajratilgan chat ID lar), NAZAR_TELEGRAM_HOOK_SECRET. Hook secret kamida 32 belgili tasodifiy qiymat bo‘lsin.
3. Database webhook/trigger orqali faqat kerakli eventlarni function'ga yuborish. Function URL va hook secret konfiguratsiyasini deployment paytida sozlash.
4. Android manifestda ACCESS_COARSE_LOCATION va ACCESS_FINE_LOCATION, fon rejimi talab qilinsa alohida foreground service va Android versiyalariga mos ruxsatlar qo‘shish. Faqat faol buyurtma davomida ishlatish.
5. `mobile/pubspec.yaml` ga geolocator dependency qo‘shish; `mobile/lib/services/courier_gps_service.dart` hozircha tayyor integratsiya helperidir. Uni buyurtma qabul qilish va yakunlash oqimlariga bog‘lash kerak.
6. Customer tracking view: `courier_locations` jadvalidan faqat o‘z order_id si bo‘yicha Realtime tinglash, stale koordinatani (masalan 2 daqiqadan eski) eskirgan deb ko‘rsatish. Xaritada kuryer markerini ko‘rsatish.
7. Admin QA: super_admin/admin/operator/supervisor rollari, courier approve/reject, availability, buyurtma statusi, hudud/shahar/tarif CRUD, audit log. Operator va supervisor ruxsatlarini alohida tekshirish.

## Xavfsizlik va mahsulot qarorlari
- Telegram bot tokeni hech qachon Flutter ilovasiga yoki GitHub kodiga yozilmaydi.
- GPS lokatsiya tarixi yig‘ilmaydi: har bir buyurtma uchun faqat eng so‘nggi nuqta saqlanadi.
- Mijoz/kuryer telefon raqamlari Telegramga yuborilmaydi va bir-biriga ko‘rsatilmaydi.
- Hozirgi migration va Edge Function kodlari feature branchda. Production DB ga migration qo‘llanmagan, Edge Function deploy qilinmagan.
