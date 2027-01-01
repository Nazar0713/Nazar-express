# Existing Supabase test project — staging readiness

Decision: reuse the existing `Nazar Express Security Test` project as the isolated staging target. Do not create a third Supabase project.

## Verified project state

- Project ref: `ehjrgbbswebiqfyuwbmm`
- Region: `ap-northeast-1`
- Status: `ACTIVE_HEALTHY`
- Organization plan: Free; two active project limit is already reached.
- Production project remains separate: `gngzbkqmgmouelsvtjqo`.

## Current test project checks

- Supabase security/performance/health checks returned no findings; all three check categories were complete.
- Public schema currently has zero application tables and zero application functions.
- One staging-only migration exists: `staging_revoke_postgres_public_default_privileges`.
- The `postgres` default ACL for future public objects was tightened by that migration.
- Platform-managed `supabase_admin` default ACLs were not modified.
- Required extensions already installed include `pgcrypto` (schema `extensions`), `supabase_vault` (schema `vault`), `pg_stat_statements` (schema `extensions`), and `uuid-ossp` (schema `extensions`).
- `pg_net` is available in the extension catalog but is **not installed** in the test project. The current Production schema dump contains only its CREATE EXTENSION statement; a text scan found no `net.*` function references in the exported schema. Keep it uninstalled unless a reviewed integration migration demonstrates that it is required. `pg_cron` is also not installed and is not included in the staging baseline candidate.

## Safe deployment boundary

The local disposable Supabase CI restore and contact-privacy role matrix passed. This does not yet establish the managed test project's full application schema baseline.

Do not apply the Production schema dump directly with `apply_migration` or SQL Editor: that dump is not a versioned application migration and includes platform-specific ownership/grant assumptions. Do not use Production credentials for staging operations.

Before managed staging deployment:
1. Create a versioned baseline migration from reviewed application schema objects only, excluding Supabase-managed schemas, reserved roles, production data, and platform-owned default ACLs.
2. Review and test that baseline against a clean local Supabase stack.
3. Apply the baseline to this isolated test project using its staging-only database credentials / supported CLI path.
4. Verify object counts, extensions, RLS, function grants and SECURITY DEFINER search paths.
5. Apply PR #58 then PR #59 and run the real managed-project role matrix.
6. Verify Telegram and service-role integrations with staging-only secrets.

No full schema baseline or PR #58/#59 migration has been applied to the managed test project. Production remains unchanged.


## Follow-up verification — 2027-01-01

A live read-only extension query confirmed the installed extensions:
`pgcrypto`, `supabase_vault`, `pg_stat_statements`, and `uuid-ossp`.
The extension catalog lists `pg_net`, but `pg_extension` has no installed
row for it. No current exported SQL function body references `net.*`.
Do not install optional extensions speculatively.

No schema migration has been applied to the managed test project. Production
is unchanged.


## Application schema dependency review

The Production schema-only SQL was scanned for cross-schema references.
The application functions rely on:
- Supabase Auth helpers `auth.uid()` and `auth.role()`.
- Supabase Vault view `vault.decrypted_secrets`.
- `extensions.digest`, `extensions.gen_random_bytes` from pgcrypto.

The existing test project already has Supabase Vault and pgcrypto installed,
so those specific dependencies are present. The schema dump has no references
to `net.*` or `cron.*`; therefore pg_net and pg_cron were excluded from the
staging restore candidate. This is based on the current exported schema only;
Telegram Edge Function / external worker deployment dependencies must still
be tested separately.

## Latest CI

The commit that recorded the exact extension state triggered:
https://github.com/Nazar0713/Nazar-express/actions/runs/53097284791

At the time of this note, the run was queued. The preceding equivalent local
restore and role-matrix runs were successful. This docs-only change does not
change database behavior.
