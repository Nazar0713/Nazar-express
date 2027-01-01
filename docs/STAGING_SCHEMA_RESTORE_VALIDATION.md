# Sanitized staging schema validation

Validated artifact: `nazar-express-staging-schema-sanitized-v2.sql`

SHA-256:
`90b2121d8861b01964a7027f4fec4243d95733dc38e87521e34cedbfc952de49`

## Dump checks

- 20 public table definitions.
- 42 public function definitions.
- 21 RLS policies.
- RLS enabled on all 20 public tables.
- Nine broad postgres default-grant statements removed.
- pg_cron and pg_net extension-creation statements removed from this candidate.
- No top-level data-loading COPY / INSERT statements.

## Applied staging-only preflight

On isolated project `ehjrgbbswebiqfyuwbmm`, migration
`staging_revoke_postgres_public_default_privileges` succeeded. A follow-up
query confirmed that the postgres default ACL for public now contains only
owner privileges. The test project's public schema still has zero tables.

## Important managed-platform limitation

The test project still has broad default ACL entries for the platform-managed
`supabase_admin` role. These were deliberately not modified. Do not attempt
to revoke or rewrite them through an application migration without an
explicitly supported Supabase procedure.

The sanitized schema file is not an approved restore script for a managed
Supabase project. Supabase's platform-to-self-hosted restore guide uses
Supabase CLI's filtered dump, and explicitly warns that raw pg_dump includes
internal schemas and reserved roles. That guide does not establish that a
raw schema-only dump can be safely replayed into another managed Supabase
project via SQL editor / apply_migration.

## Next safe route

1. Re-export a schema-only dump with the Supabase CLI's platform-aware
   filtering, using the test project's supported connection method, without
   exporting auth/storage data or secrets.
2. Compare the filtered dump against the empty test project's managed schemas,
   roles, and installed extensions.
3. Build a disposable local Supabase restore and run the complete schema
   import there first.
4. Only after a clean local restore and a supported managed-project import
   method are confirmed, restore the isolated test project.
5. Apply PR #58 then PR #59 and run the role matrix.

No full schema restore or application migration has been run. Production was
not changed.
