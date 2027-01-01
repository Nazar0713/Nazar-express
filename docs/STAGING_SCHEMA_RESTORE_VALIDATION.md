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

The schema-only file is a candidate restore input, not a proof of successful restore. It has not been executed against staging. The staging project remains unchanged. A controlled restore still requires confirming a safe reset/recovery path and reviewing Supabase-managed schemas and roles.
