# Delivery-code plaintext notification exposure

Date: 2026-12-31

## Finding

The HMAC migration protects the digest in `public.delivery_codes.code_hash`, but it does not by itself protect the actual four-digit code while it is delivered to the customer.

The current `request_delivery_confirmation` RPC inserts the raw code into `public.notifications.body`. The Flutter `NotificationsPage` selects and displays that body. Therefore, a database backup or privileged reader of the notifications table may still obtain active codes in plaintext. HMAC does not mitigate this second storage location.

Production currently has recipient-scoped RLS policies for notification reads, and the app queries notifications for the authenticated recipient. This limits ordinary cross-customer access, but does not protect backups or privileged database access.

## Recommended correction

Do not put the raw code in `notifications.body`. Instead:

1. Keep the notification body generic (e.g. "Kuryer yetkazib berishni tasdiqlash kodini so‘radi. Ilovada kodni ko‘ring.").
2. Add a dedicated encrypted-code column to `delivery_codes` (for example `code_ciphertext bytea`).
3. Use a separate Vault secret for encryption. Do not reuse the HMAC key for encryption.
4. Encrypt the code inside the SECURITY DEFINER request RPC using `extensions.pgp_sym_encrypt`.
5. Add a narrow authenticated RPC that returns the decrypted code only when `auth.uid() = orders.customer_id`, order status is `awaiting_confirmation`, code is unconsumed and unexpired, and the row belongs to that order.
6. Keep the assigned-courier confirmation RPC verifying only the HMAC digest. Never return the decrypted code to a courier or admin through the customer RPC.
7. Update Flutter notification UI to show a "Kodni ko‘rish" action for `delivery_confirmation` notifications and fetch the code only on tap. Do not cache it or include it in analytics/logging.
8. Remove or redact historical plaintext code notification bodies where retention and audit requirements permit. Existing backups may still contain prior plaintext codes.

## Important implementation detail

Use a distinct Vault key for encryption and HMAC. The encryption secret should be generated inside PostgreSQL and never returned to the app. The customer RPC must fail closed if the secret is missing.

## Status

This is a confirmed code-path finding and a remediation design. No code or database changes were made for this item yet. The HMAC migration remains Draft and must not be merged or deployed until this plaintext notification exposure is fixed and staging tests pass.
