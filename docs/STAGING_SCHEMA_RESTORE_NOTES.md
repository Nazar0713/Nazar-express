# Staging schema restore notes

The staging schema-only dump is not applied automatically.

## Verified dump contents

- 20 public tables, 42 public functions, 21 public RLS policies.
- No top-level data-loading `COPY` or `INSERT INTO` statements; INSERT statements occur inside stored function bodies.
- The dump requests six extensions: `pg_cron`, `pg_net`, `pg_stat_statements`, `pgcrypto`, `supabase_vault`, and `uuid-ossp`.

## Staging extension decision

The test project already has `pgcrypto`, `supabase_vault`, `pg_stat_statements`, and `uuid-ossp` installed. The dump's application functions reference `extensions.digest`, `extensions.gen_random_bytes`, and `vault.decrypted_secrets`. Those required extensions / schemas must remain available.

The exported schema has no references to `cron.*` or `net.*`. Therefore the staging sanitizer removes only the `CREATE EXTENSION` statements for `pg_cron` and `pg_net`, avoiding unnecessary scheduler or network-extension activation during baseline restore. If a later staging test requires Telegram HTTP delivery, enable and test `pg_net` separately through the Supabase-supported extension controls.

## Default privileges

The sanitizer removes exactly nine broad `ALTER DEFAULT PRIVILEGES` grants for `anon`, `authenticated`, and `service_role` on future public tables, sequences, and functions created by `postgres`. It preserves the explicit per-object grants in the dump and the default grants for the owner role.

## Safety boundary

- Do not execute this dump against Production.
- Do not run a full schema restore until a disposable staging reset / recovery path is confirmed.
- Do not alter Supabase-managed `supabase_admin` default privileges.
- After restore, verify extension state, schema object counts, RLS policies, explicit grants, and SECURITY DEFINER function settings before applying PR #58 / #59.
- No staging restore or Production migration has been performed as part of this work.
