# Supabase security-test project readiness audit

Date: 2027-01-01
Scope: read-only inspection plus a read-only HMAC primitive self-test.
No secrets were created, read, or changed. No migrations or application schema were applied.

## Project separation

- A separate Supabase project named `Nazar Express Security Test` exists and reports `ACTIVE_HEALTHY`.
- Its project reference differs from the project named `Nazar Express`.
- This is a standalone project, not a Supabase development branch of the main project.
- The main project's branch listing currently shows only its `main` branch.

## Cryptographic prerequisites

- PostgreSQL 17.12 is available in the security-test project.
- `supabase_vault` 0.3.2 is installed in schema `vault`.
- `vault.decrypted_secrets` exists.
- `pgcrypto` 1.3 is installed in schema `extensions`.
- `extensions.hmac(bytea, bytea, text)` exists and was exercised in a read-only SELECT using a fixed dummy test key:
  - same input produced the same HMAC;
  - changing the order identifier changed the HMAC.
- This test validates the installed primitive only. It does not validate the application delivery-code flow or the security of a provisioned secret.

## Vault access posture

- No secret with a name matching `delivery_code_hmac_v%` exists.
- `vault.decrypted_secrets` has no grants to `anon`, `authenticated`, or `public` in the inspected grant view.
- The `postgres` role can read the Vault view and has schema usage.
- The Vault `create_secret` routine exists.
- No secret values or secret names were enumerated or returned.

## Application-schema readiness

- The `public` schema currently contains zero tables.
- No `request_delivery_confirmation` or `confirm_delivery_code` functions exist in this project.
- The project migration history contains only `20270101045944` (`staging_revoke_postgres_public_default_privileges`).
- Supabase security, performance, and health issue checks returned no findings; because the application schema is absent, this is not evidence that the full Nazar Express schema is clean.

## Decision

The environment has the Vault and HMAC database prerequisites, but it is not yet a usable integration-test database for the current Nazar Express application. Do not provision a production secret here and do not apply the full application migration set until migration-history reconciliation is complete.

Next safe step:
1. Reconcile the test branch's migration files with the main project's recorded migration history without changing either history.
2. Build an isolated, synthetic-data-only application schema in this security-test project after review.
3. Then provision a test-only HMAC secret out of band and verify the actual delivery RPCs, role grants, key rotation, and failure-closed behavior.
4. Keep Production untouched.
