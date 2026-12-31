# Production schema baseline — extraction status

Date: 2026-12-31
Source: read-only catalog inspection of Supabase project `gngzbkqmgmouelsvtjqo`.
Scope: schema metadata and definitions only. No customer/order rows, credentials, Vault values, or secret contents are included.

## Verified live public-schema inventory

- 20 ordinary public tables; all 20 have row-level security enabled.
- 3 public enum types:
  - `app_role`: customer, courier, admin
  - `courier_review_status`: pending, approved, rejected
  - `order_status`: pending, assigned, picked_up, in_transit, awaiting_confirmation, completed, cancelled, failed
- 42 public functions.
- 8 non-internal public triggers:
  - orders: courier notification trigger and Telegram outbox insert/update triggers
  - service_cities: admin audit and active-region validation
  - service_regions: disable child cities and admin audit
  - tariffs: admin audit
- 21 public RLS policies.
- 58 Production migration-ledger entries.
- The live schema includes 3 sequences for identity columns.

## Table definitions extracted

Column names, PostgreSQL types, nullability, identity attributes, and default expressions have been read from the live catalog. The following 20 public tables were confirmed:

`admin_audit_logs`, `admin_memberships`, `ai_agents`, `ai_messages`, `ai_task_results`, `ai_tasks`, `delivery_codes`, `notifications`, `order_contacts`, `order_events`, `orders`, `profiles`, `service_cities`, `service_regions`, `tariffs`, `telegram_bot_sessions`, `telegram_chat_links`, `telegram_link_tokens`, `telegram_message_outbox`, `telegram_processed_updates`.

Constraint definitions, index definitions, RLS expressions, and trigger definitions have also been extracted. This is metadata only; no table data was exported.

## Repository history reconciliation

The GitHub `main` branch and the audit branch `backend/production-schema-catalog` each contain 43 migration files. Comparing filename suffixes with the Production migration ledger names yields:

- 39 ledger names matched to repository files.
- 19 Production ledger entries have no same-named repository file.
- 5 repository files have suffixes not represented in the Production ledger.
- Duplicate timestamp prefixes exist:
  - `20261221150000` is used by two migration files.
  - `20261221160000` is used by two migration files.

These are migration-history reconciliation gaps, not proof that the underlying SQL effects are missing. The Production schema already contains the current effects of some of those migrations. Do not rename migration files or alter `supabase_migrations.schema_migrations` until the original SQL and deployment history are traced.

## Important differences from Draft PR #53

The live Production `profiles` table does not contain `requires_delivery_code`.
The live Production `delivery_codes` table does not contain `hash_version` or `code_ciphertext`.
Therefore PR #53's preference, HMAC and encryption migrations are not deployed to Production. The live delivery confirmation function still uses the legacy SHA-256 flow and the no-code compatibility path remains active.

PR #53 now contains encrypted customer-only code retrieval and a fail-closed migration that attempts to preserve both legacy SHA-256 and intermediate HMAC codes before redacting plaintext notification bodies. Its SQL parser and Flutter checks have passed, but it remains Draft: Vault access, migration execution, customer-only role isolation, delivery lifecycle behavior and the historical-code migration must still be verified against restored staging. Do not deploy this draft.

## Baseline readiness

**Status: extraction in progress — not yet a restorable baseline.**

The table-column DDL, constraints, indexes, policies, enums, and trigger definitions have been captured as separate catalog outputs. A complete executable baseline is not being published yet because:

1. All 42 function bodies and their exact grants must be captured in bounded batches and assembled without truncation.
2. Function dependencies and creation order must be resolved, including auth trigger dependencies and helper functions.
3. Sequences, identity ownership, table grants, function grants, schema privileges, and default privileges must be reconciled.
4. Extension prerequisites and Supabase-managed schemas (auth, storage, realtime, vault, extensions, cron/net where required) must be accounted for. A baseline must not attempt to recreate Supabase-managed internals blindly.
5. The clean baseline must be restored in an isolated disposable database and compared against the Production catalog before it is considered usable.

The separate project named “Nazar Express Security Test” was re-checked on 2026-12-31: it is `ACTIVE_HEALTHY`, has zero public tables, and its migration ledger is empty (zero entries). It is not a restored staging baseline and must not receive application migrations until the schema has been restored and verified.

## Safety

- No Production DDL/DML was executed.
- No Security Test database migration was applied.
- No branch was merged or reset.
- No customer data, authentication secrets, or Vault secret values were exported.
- This document is a recovery inventory, not an approved restore script.

## Catalog snapshot artifact

A schema-only catalog snapshot has been committed at `docs/production-schema-catalog-snapshot.sql`. It contains:
- 3 public enum definitions;
- 20 public table definitions (columns, defaults, identity);
- 81 constraints;
- 24 secondary indexes (constraint-backed indexes are created by the constraints);
- 42 complete public function definitions;
- 20 RLS-enable statements and 21 policies;
- 8 trigger definitions;
- 161 table privilege statements and 105 function EXECUTE privilege statements.

A grant-signature formatting issue was corrected to use PostgreSQL's canonical argument-type list. The function definitions were also corrected to include statement-ending semicolons.

### Parser CI result — passed

The dedicated PostgreSQL parser workflow completed successfully:

- Workflow: **Schema catalog snapshot SQL parse**
- Run: [53008080997](https://github.com/Nazar0713/Nazar-express/actions/runs/53008080997)
- Job: `parse-snapshot` — success
- Parse step: success
- Snapshot commit: `5db6d6cba792a3b43e911d50c084787437c388a0`

The current PR #50 head is `334b746ec6322f8c38e8ed6d4160ea258d34acbe`, one documentation-only commit ahead of the parsed snapshot commit. The SQL snapshot itself was unchanged after the successful parse. This validates PostgreSQL syntax parsing only; it does not prove that the snapshot restores cleanly or reproduces Production behavior.

## Preferred authoritative dump path

Supabase's supported method for a true schema dump is `supabase db dump --remote ...`, which runs a Supabase-filtered `pg_dump` and excludes managed internals. The handcrafted catalog snapshot is useful for inspection, but it cannot safely replace a supported full schema dump. The next step requires an authorized environment with Supabase CLI and a secure database connection; credentials must not be placed in GitHub or chat.

Reference: https://supabase.com/docs/reference/cli/supabase-db-dump

## Additional Supabase-managed customizations and privilege risk

The live catalog also has project-specific objects on Supabase-managed schemas:
- `auth.users` trigger `on_auth_user_created` calling `public.handle_new_user()`.
- Two custom policies on `storage.objects` for parcel-photo reads and uploads.

These were added to the catalog snapshot as customizations only. The managed `auth` and `storage` tables themselves must not be recreated from this file.

**Critical finding — broad default privileges:** the live `pg_default_acl` catalog shows that both `postgres` and `supabase_admin` have default privileges in `public` granting ALL table, sequence and function privileges to `anon`, `authenticated` and `service_role`. This applies to future objects created by those owners. Existing RLS policies do not automatically make future tables safe: a newly created table may be reachable unless RLS and explicit grants are set as part of its creation.

No default privileges were changed. Do not copy these broad defaults into a new test environment without a deliberate security decision. This finding should be treated as a high-priority hardening item, but any Production change must be separately reviewed and tested first.

## Secure schema-only dump workflow

A manual GitHub Actions workflow was added at `.github/workflows/production-schema-dump.yml`. It:
- runs only when manually dispatched;
- reads the database connection URL from the `SUPABASE_DB_URL` Actions secret;
- runs the supported Supabase CLI schema-only dump;
- uploads the resulting SQL as a short-retention artifact (3 days);
- does not print or commit the connection URL or schema dump to the repository.

The workflow has not been dispatched because the repository secret is not visible to this integration. To enable it, add a GitHub Actions repository secret named `SUPABASE_DB_URL` using the Production database connection string, then manually run **Export Production schema-only dump**. Do not paste the database URL or password into chat or commit it to Git.


## Live extension and security-advisor checks — 2026-12-31

Read-only Supabase inspection confirmed that Production has the required extension prerequisites installed:
- `pgcrypto` 1.3 in schema `extensions` (required for digest, HMAC, random bytes and PGP symmetric encryption used by PR #53).
- `supabase_vault` 0.3.2 in schema `vault`.

This confirms the extensions exist in Production only; the empty Security Test project still requires baseline restoration and prerequisite verification before runtime tests.

The Production security advisor returned these findings:
- **Warning:** leaked-password protection is disabled in Supabase Auth. Enable it in Auth password security settings after an owner/admin review.
- **Warning:** 21 authenticated-executable SECURITY DEFINER functions. This is a lint category, not proof that all 21 are vulnerabilities; each function needs an authorization review. The existing role checks and explicit grants must be preserved, and blanket EXECUTE revocation would break intended app workflows.
- The inventory separately records broad default privileges for future public objects. No advisor finding or privilege change was applied during this read-only check.

No Production or staging DDL/DML was executed.
