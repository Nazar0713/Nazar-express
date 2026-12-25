# Phase 6 — Notifications and Communication QA

## In-app notifications
1. Create an order and confirm every registered courier receives an in-app notification, regardless of availability or review status.
2. Confirm only the notification recipient can read or mark their notification as read.
3. Confirm the notification list updates while the app is open without manual refresh.
4. Confirm the unread badge increments for new notifications and decrements after marking one or all as read.
5. Confirm tapping a notification marks it read when needed and opens the user's order list.
6. Confirm the feed refreshes after the app returns from the background.
5. Confirm customer notifications appear after courier assignment, pickup, in-transit and completion.
8. Confirm notification text never includes phone numbers, exact addresses, or GPS coordinates.

## Telegram account linking
1. Request a Telegram link from the signed-in app.
2. Confirm the link expires after 10 minutes and the token is stored only as a SHA-256 hash.
3. Open the link in a private Telegram chat and press Start.
4. Confirm the Telegram chat is linked to the signed-in user exactly once.
5. Confirm a Telegram chat already linked to another user cannot be claimed.
6. Confirm the user can see link status and unlink their Telegram account from the profile.
7. Confirm a new link can be created after unlinking.

## Telegram notifications
1. Confirm a linked courier receives a new-order message regardless of availability or review status.
2. Confirm a linked customer receives messages for courier assignment, order progress and completion when the corresponding admin setting is enabled.
3. Confirm disabling each admin setting stops only that notification category.
4. Confirm Telegram messages contain no phone numbers, exact addresses or GPS coordinates.
5. Simulate Telegram API 429/5xx errors and confirm retry delays increase and stop after five attempts.
6. Confirm duplicate notification inserts do not create duplicate outbox jobs.
7. Confirm expired worker locks are recoverable after ten minutes.
8. Confirm the administrator can inspect bot health, settings, recent admin actions and queued/failed delivery counts.
9. Confirm an administrator can retry failed deliveries after correcting the underlying configuration.

## Telegram bot commands
- /help explains linking and supported commands.
- /status returns the latest active order status for the linked account.
- /status TRACKING_CODE returns a status only when the linked user is the order's customer or assigned courier.
- /order shows the latest active order summary for the linked account.
- Unlinked chats receive a safe instruction to link from the app.
- Bot replies never expose phone numbers, addresses or GPS.

## Android push notification limitation
The current Flutter app does not include Firebase Messaging or a Firebase Android configuration. In-app Realtime and Telegram delivery are covered by this phase; background Android push notifications require a Firebase project and its Android app configuration before they can be enabled and verified.

## Delivery completion without a code

1. Confirm the courier can mark an assigned order as picked up, in transit and completed without entering a customer confirmation code.
2. Confirm no customer or courier screen asks for a delivery confirmation code.
3. Confirm completion updates the order status and creates the customer's completion notification.
4. Confirm older orders left in awaiting_confirmation can be completed through the same no-code action.
