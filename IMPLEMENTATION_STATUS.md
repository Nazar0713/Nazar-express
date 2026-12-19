# Nazar Express — implementation status

## Project setup
- Android-first Flutter app in `mobile/`.
- Supabase authentication, PostgreSQL database, Row Level Security and Realtime.
- Android APK is built by GitHub Actions.
- Brand: blue `#1A73E8`, white and dark navy; Uzbek Latin is the current interface language.

## Implemented in the current MVP code
- Email/password registration and login, plus password-reset email.
- One account can use both customer and courier modes.
- Persistent customer/courier mode selector on the main app screens.
- Courier profile registration and availability switch.
- Customer order creation with sender and recipient contact details.
- Tracking code and one-time delivery confirmation code generation.
- Open-order feed for active couriers and atomic order acceptance.
- Courier status flow: assigned → picked up → in transit → awaiting recipient confirmation → completed.
- Server-side delivery-code hash storage, expiry and limited attempts.
- In-app notifications for registered couriers when a new order is created.
- Realtime refresh for order changes.
- Order status history/timeline in order cards (added in commit `a5554fc`; Android CI build is pending/needs verification).

## Still required before a complete operational launch
1. Administrator cabinet: courier review, order oversight and operational controls.
2. Admin-managed service regions and cities, with structured pickup/destination selection in the order form.
3. Tariff management and reliable server-side price calculation.
4. Full Uzbek/Russian localization, including saved language preference.
5. Courier/customer contact privacy and complete role-based access tests.
6. Push notifications and SMS/phone OTP only after real providers are configured.
7. Map/geolocation features only after selecting and configuring a map provider.
8. Automated Flutter tests, release checks, and end-to-end testing on real Android devices.

## Release quality notes
- A successful GitHub Actions build confirms compilation and APK packaging, not full device-level functionality.
- Do not uninstall the existing app when installing an update; verify the signing key remains the same.
- Do not mark an integration as active until its provider credentials and end-to-end tests are complete.
