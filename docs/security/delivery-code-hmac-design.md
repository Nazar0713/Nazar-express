# Delivery confirmation HMAC design

Status: design only; not implemented.
Scope: four-digit customer delivery confirmation codes in PR #33.
Safety: do not apply migrations to Production. Do not provision secrets until an isolated Supabase staging environment and backup/restore procedure are approved.

## 1. Why this change is needed

A four-digit numeric code has only 10,000 possible values. The current `SHA-256(code)` value can therefore be brute-forced offline if an attacker obtains a database copy containing `delivery_codes.code_hash`. A per-row salt does not remove this small search space.

Use a keyed HMAC with a dedicated, high-entropy secret that is not stored in the database table or shipped to clients. A database-only attacker who does not also obtain the secret should not be able to test code guesses offline.

## 2. Secret provisioning

- Use a dedicated Supabase Vault secret for delivery-code HMAC. Do not reuse Telegram, JWT, service-role, or other application secrets.
- Generate at least 32 cryptographically random bytes (256 bits) using a trusted secret manager or secure provisioning process.
- Store the value in Supabase Vault as base64 text, with a versioned name such as `delivery_code_hmac_v1`.
- Provision it through an approved secure operator workflow. Never put the secret value in a SQL migration, repository, issue, chat, mobile app, GitHub Actions output, or application logs.
- Verify that the Vault extension/schema and `vault.decrypted_secrets` view are available in the isolated staging project, and verify the function owner can read only the required secret. Do not assume Vault is enabled merely because the project uses Supabase.
- Do not expose a general-purpose secret-reading RPC to `anon` or `authenticated`.

## 3. HMAC construction

For a delivery code, calculate:

`HMAC-SHA-256(key_vN, UTF8("nazar-express:delivery-code:v1:" || order_id || ":" || code))`

The fixed purpose prefix provides domain separation; the order UUID prevents the same code from producing the same digest across different orders.

- Store only a versioned digest, for example `hmac:v1:<lowercase-hex-digest>`, in `delivery_codes.code_hash`.
- Keep the plaintext code only in the local variable needed to send the customer notification. Never return it to the courier app or include it in audit logs.
- The request RPC must use the active key version.
- The confirmation RPC must parse the stored version and use that matching Vault key version. Reject unknown or malformed versions safely.
- Keep the existing five-attempt limit, expiry, order lock, assigned-courier check, customer preference check, and order-state checks. HMAC does not replace these controls.
- Avoid returning distinguishable errors that reveal whether an order, code row, or key version exists.

## 4. Rotation plan

- Introduce a new key version rather than overwriting an existing key.
- New codes are generated with the new active version.
- Confirmation continues to accept the previous version only for codes already issued with it.
- Retain the previous key for at least the maximum code lifetime (currently 24 hours) plus a safety margin and deployment overlap.
- After all old-version codes have expired or been invalidated, remove the old Vault secret through the approved secret-management process.
- Never delete the old key before confirming that no valid code row still references its version.

## 5. Migration and rollout sequence

1. Obtain explicit approval for an isolated Supabase staging environment and confirm its project reference is not Production.
2. Confirm a tested backup/restore path and reconcile the repository migration history before applying any new migration.
3. Verify Vault availability, secret access, pgcrypto HMAC function availability/schema, and the database function owner in staging.
4. Provision the staging-only HMAC secret out of band.
5. Add a new forward-only migration that updates both `request_delivery_confirmation(uuid)` and `confirm_delivery_code(uuid,text)` atomically and preserves all existing authorization/state/attempt checks.
6. Ensure the migration fails closed if the required Vault secret or HMAC function is unavailable; never silently fall back to plain SHA-256.
7. Test successful confirmation, wrong-code attempts, fifth-attempt rejection, expiry, reissue, replay, unknown key version, missing secret, and concurrent confirmation.
8. Verify that database dumps containing `delivery_codes` do not permit offline code verification without the Vault key.
9. Only after independent review and staging sign-off should a separate Production rollout be considered. This document does not authorize that rollout.

## 6. Required tests

- The same code and order produce the same HMAC only under the same key version.
- The same code for different order UUIDs produces different digests.
- A wrong code never completes an order and increments attempts exactly once.
- A correct code completes the assigned order exactly once.
- Expired, consumed, malformed, unknown-version, and over-limit codes are rejected.
- A missing Vault secret causes code issuance and confirmation to fail closed; there is no SHA-256 fallback.
- Anonymous and unauthorized users cannot call the RPCs.
- The plaintext code and HMAC secret never appear in logs, audit records, API responses, or client storage.
- Key rotation accepts still-valid old-version codes while issuing only new-version codes.
- Existing rows using legacy SHA-256 are invalidated or migrated through a deliberate, tested path; never reinterpret an old SHA-256 digest as an HMAC digest.

## 7. Current blockers

- No isolated Supabase staging environment is approved or available.
- No dedicated delivery-code HMAC secret has been provisioned in Vault.
- The repository migration history still needs reconciliation with the Production history; do not rerun or rewrite historical migrations to work around this.
- Database integration tests and Android real-device tests remain outstanding.

Until these blockers are resolved, retain the current test-branch implementation and do not deploy it to Production.
