# Phase 7 — UI/UX quality assurance

This checklist covers the customer/courier app and the administrator build. It is a review guide; items are not marked as device-tested until they are checked on a real Android device.

## Automated checks
- [ ] Flutter static analysis passes.
- [ ] Flutter tests pass.
- [ ] Customer/courier Android debug APK builds.
- [ ] Administrator Android debug APK builds.

## Entry and account flow
- [ ] Customer and courier entry choices are clearly separated.
- [ ] Login, registration, password visibility and password reset controls are usable.
- [ ] Returning users land in the last selected customer/courier mode when their profile supports that mode.
- [ ] Users without a courier profile cannot enter courier mode.
- [ ] Administrator app continues to check server-side administrator membership.

## Customer flow
- [ ] Main screen has a clear action to create a delivery.
- [ ] Required fields show understandable validation messages.
- [ ] Pickup origin is Qarshi and destination selection follows configured service areas.
- [ ] Price is shown only after a successful quote.
- [ ] Successful order creation shows a tracking code and the calculated price.
- [ ] Customer sees only their own orders and permitted contact information.

## Courier flow
- [ ] Open orders are visible only when courier eligibility and availability rules allow them.
- [ ] Open-order details do not expose phone numbers.
- [ ] Accepted order details are restricted to the assigned courier.
- [ ] Status actions follow the permitted transition sequence.
- [ ] Delivery completion does not ask for a confirmation code.

## Notifications and profile
- [ ] Unread notification badge updates after reading notifications.
- [ ] Notification feed refreshes after returning to the app.
- [ ] Telegram link, refresh and unlink controls explain their result clearly.
- [ ] Profile validation messages are understandable and do not expose backend details.

## Administrator flow
- [ ] Administrator access is rechecked by the server.
- [ ] Each staff role sees only the actions allowed to that role.
- [ ] Order, courier, service-area, city and tariff actions provide clear success/failure feedback.
- [ ] Only Super Admin can delete order history.
- [ ] Audit and deleted-order views remain Super Admin-only.

## Visual and accessibility review
- [ ] Light theme: text, inputs, cards, buttons and dialogs have readable contrast.
- [ ] Dark theme: order form fields, section labels and status messages remain readable.
- [ ] Small Android screens do not clip important controls.
- [ ] Larger system font sizes do not hide primary actions.
- [ ] Keyboard does not cover the active form field or submit button.
- [ ] Buttons and icon-only controls have clear labels/tooltips where appropriate.
- [ ] Loading, empty, offline and error states each explain what the user can do next.

## Known limitations
- CI builds are not a substitute for testing on physical Android devices.
- Background Android push requires Firebase configuration and is outside this phase.
- No production database migration, Edge Function deployment or secret change is part of this phase.
