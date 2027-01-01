# Sanitized staging schema validation

Validated artifact: `nazar-express-staging-schema-sanitized-v2.sql`

SHA-256:
`90b2121d8861b01964a7027f4fec4243d95733dc38e87521e34cedbfc952de49`

## Dump provenance

The repository workflow `.github/workflows/production-schema-dump.yml` exports
the schema using:

```sh
npx --yes supabase@latest db dump --db-url "$SUPABASE_DB_URL" -f production-schema.sql
```

This is the Supabase CLI dump command, not a direct raw `pg_dump` invocation.
Supabase documents that `supabase db dump` applies platform-specific filtering
to exclude internal schemas and reserved roles. The previous description of
this artifact as a raw pg_dump was inaccurate and is corrected here.

Reference: https://supabase.com/docs/guides/self-hosting/restore-from-platform

## Candidate dump checks

- 20 public table definitions.
- 42 public function definitions.
- 21 RLS policies.
- RLS enabled on all 20 public tables.
- Nine broad postgres default-grant statements removed by the staging
  sanitizer.
- pg_cron and pg_net extension-creation statements removed from this
  staging candidate; this is a deliberate staging-only adjustment, not a
  claim that the source project lacks those extensions.
- No top-level data-loading COPY / INSERT statements.

## Applied staging-only preflight

On isolated project `ehjrgbbswebiqfyuwbmm`, migration
`staging_revoke_postgres_public_default_privileges` succeeded. A follow-up
query confirmed that the postgres default ACL for public now contains only
owner privileges. The test project's public schema still has zero tables.

The platform-managed `supabase_admin` default ACL was left untouched.
No Production changes were made.

## Restore boundary

The cited Supabase restore guide documents platform-to-self-hosted restore.
It does not explicitly approve replaying a complete project dump into another
managed Supabase project using SQL Editor or `apply_migration`. Therefore the
current sanitized file remains a candidate for isolated validation, not an
approved managed-project restore procedure.

The current execution environment has no local Supabase CLI or Docker binary,
so a disposable local Supabase restore has not yet been run here. Do not claim
that local restore validation has passed.

## Next safe route

1. Run a disposable local Supabase stack in a Docker-enabled CI runner.
2. Restore the sanitized schema into that local database and verify all
   expected objects, extensions, RLS policies, grants and SECURITY DEFINER
   settings.
3. Review any SQL statements that assume platform-managed schemas or roles.
4. Only then identify a supported way to establish the same baseline in the
   isolated managed staging project. Do not use a raw schema replay there
   until that method is confirmed.
5. Apply PR #58 then PR #59 only after the staging baseline is proven, and
   execute the documented role matrix.

No full schema restore or application migration has been run on staging.
