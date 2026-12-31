# Delivery confirmation code hashing security review

Date: 2026-12-31

## Finding

The current delivery-code flow stores `SHA-256(code)` in `public.delivery_codes.code_hash` and verifies by recomputing the same digest. The code is four decimal digits, so the complete search space is only 10,000 values. A party who obtains a database backup or a read copy of `delivery_codes` can test all candidates offline. The online five-attempt limit does not protect against this offline attack.

This is a defense-in-depth weakness, not evidence that the table is currently exposed to ordinary authenticated users. Production currently grants direct `delivery_codes` table access only to `postgres` and `service_role`; the app should continue to access it only through narrowly scoped RPCs.

## Production read-only checks

- `pgcrypto` is installed in schema `extensions`.
- Supabase Vault (`supabase_vault`) is installed in schema `vault`.
- Vault currently contains secrets named `telegram_webhook_secret` and `telegram_worker_secret`.
- No delivery-code HMAC secret was found by name.
- Do not reuse either Telegram secret for delivery-code hashing.
- Secret values were not selected, printed, or copied.

## Recommended change

Use HMAC-SHA-256 with a dedicated random 256-bit secret stored in Supabase Vault. Both code generation and code verification must use the same secret. Keep the secret out of Flutter, Git, SQL migration text, logs, and notifications.

Suggested database-side design:

1. Create a dedicated Vault secret with a unique name, only if it does not already exist. Generate its value inside PostgreSQL using cryptographically secure random bytes.
2. In the SECURITY DEFINER RPCs, read only that named secret from `vault.decrypted_secrets` and compute `extensions.hmac(convert_to(code, 'UTF8'), convert_to(secret, 'UTF8'), 'sha256')`.
3. Store only the HMAC digest in `delivery_codes.code_hash`.
4. Verify using the same HMAC operation; keep the existing expiry, attempt counter, row lock, assigned-courier check, and one-time consumption behavior.
5. Fail closed if the Vault secret is missing or duplicated. Never fall back to plain SHA-256.
6. Ensure the secret is not returned by any RPC and is not readable by `anon` or `authenticated`.
7. Test a new HMAC code, a wrong code, expired code, replay, five-attempt limit, missing secret, and redelivery invalidation in isolated staging.

## Compatibility and rollout warning

Existing rows contain plain SHA-256 digests and cannot be verified using HMAC. The migration must account for in-flight orders. Before switching the verifier, either safely invalidate outstanding delivery codes and require a new code, or implement an explicitly versioned hash scheme. Do not silently reinterpret existing hashes.

## Status

This is a review and implementation plan only. No Vault secret was created or changed. No Production migration or data was modified. Do not merge or deploy until the HMAC migration and all staging tests have passed.
