# Delivery-code plaintext notification exposure

Date: 2026-12-31

## Finding

The initial delivery-code implementation inserted the raw four-digit code into `public.notifications.body`, and the Flutter notifications page displayed that body. This exposed active codes to privileged database readers and backups. HMAC protection of `delivery_codes.code_hash` did not protect this second plaintext copy.

## Remediation implemented in the Draft branch

Migration: `supabase/migrations/20261231170000_encrypt_customer_delivery_code.sql`

- Adds `delivery_codes.code_ciphertext bytea`.
- Creates a separate 256-bit encryption secret in Supabase Vault named `nazar_delivery_code_encryption_v1`. It is distinct from the HMAC key and Telegram secrets.
- Replaces `request_delivery_confirmation` so the code is stored as HMAC plus PGP-symmetric ciphertext; notification body contains only generic text.
- Adds `get_my_delivery_confirmation_code(uuid)`, which checks `auth.uid() = orders.customer_id`, requires `awaiting_confirmation`, and rejects missing, expired or consumed codes.
- Grants the retrieval RPC to authenticated only; courier confirmation continues to validate the HMAC and does not return the decrypted code.
- Before redaction, migrates still-active legacy SHA-256 and intermediate HMAC codes from their matching notification into ciphertext only after verifying the extracted four-digit code against the existing SHA-256 or Vault HMAC digest.
- Aborts the migration if an unexpired, unconsumed legacy code cannot be safely matched and encrypted, preventing the customer from losing the only usable code.
- Redacts matching historical plaintext delivery-code notification bodies in the live table when this migration is applied. Historical backups may still contain old plaintext values.
- Updates Flutter to show a customer-facing “Tasdiqlash kodini ko‘rish” action and fetch the code only when tapped.

## Remaining security and validation requirements

- This remediation is committed to the Draft PR branch but has not been executed against PostgreSQL or Supabase.
- Verify Vault permissions and both secret lookups under the actual SECURITY DEFINER owner.
- Test that a customer can retrieve only their own order's active code; another customer, assigned courier, unassigned courier, admin, anon and unauthenticated caller must not retrieve it.
- Test expiry, consumed code, order status changes, missing key, malformed ciphertext and key rotation behavior.
- Confirm historical redaction scope and retention requirements before Production rollout.
- Check that the customer app does not persist the returned code in logs, analytics, local storage or crash reports.

## Status

The original plaintext-notification issue has a code-level remediation in the Draft branch. It is **not yet verified as fixed in a running database**. Do not merge or deploy until SQL parser, Flutter checks, isolated staging integration tests and security-role tests pass. No Production or staging database was changed for this remediation.
