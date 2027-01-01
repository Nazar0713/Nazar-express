# Sanitized staging schema validation

Validated artifact: `nazar-express-staging-schema-sanitized-v2.sql`

SHA-256:
`90b2121d8861b01964a7027f4fec4243d95733dc38e87521e34cedbfc952de49`

Observed checks against the generated file:
- 20 `CREATE TABLE IF NOT EXISTS "public"` statements.
- 42 `CREATE OR REPLACE FUNCTION "public"` statements.
- 21 `CREATE POLICY` statements.
- 20 `ALTER TABLE "public"... ENABLE ROW LEVEL SECURITY` statements.
- No `pg_cron` or `pg_net` extension creation statements.
- Four required extensions remain: `pg_stat_statements`, `pgcrypto`, `supabase_vault`, and `uuid-ossp`.
- No broad default `GRANT ALL` statements remain for `anon`, `authenticated`, or `service_role`.
- The three default `GRANT ALL` statements to the owner role `postgres` are intentionally preserved.
- No top-level data-loading `COPY` or `INSERT INTO` statements were found; function-body SQL inserts are part of the schema definition.

## Staging preflight actually applied

On the isolated test project only (ehjrgbbswebiqfyuwbmm), migration
staging_revoke_postgres_public_default_privileges was applied successfully.
It revokes default grants to anon, authenticated, and service_role for
future public tables, sequences, and functions created by postgres.

A follow-up read-only query confirmed that the postgres default ACL in
public now contains only owner privileges. The existing supabase_admin
default ACL was deliberately left untouched because it is platform-managed.
The test project's public schema still has zero tables; no schema restore
or application migration has been run.

The schema-only file remains a candidate restore input, not proof of a
successful restore. A controlled restore still requires a verified safe reset
and recovery path and a final review of Supabase-managed schemas and roles.
Production was not changed.
