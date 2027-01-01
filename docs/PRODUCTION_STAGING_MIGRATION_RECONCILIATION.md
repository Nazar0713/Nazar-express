# Production / staging migration reconciliation

Date checked: 2027-01-01

## Verified database state

- Production project: `gngzbkqmgmouelsvtjqo`
- Test project: `ehjrgbbswebiqfyuwbmm`
- Production migration ledger: 58 rows.
- Test migration ledger: 0 rows.
- Test project's `public` schema: empty at the time of inspection.
- No migration was applied to either project during this audit.

## Confirmed feature overlap

Production already contains:
- `orders.deleted_at`, `orders.deleted_by`, and `orders.deletion_reason`.
- `super_admin_delete_order(uuid, text)`.
- `super_admin_list_deleted_orders()`.
- `super_admin_restore_order(uuid)`.

The Git branch contains migration files for the same soft-delete / restore feature under different version prefixes. These must not be replayed blindly into the empty test database: first compare their full SQL against the already-applied Production history and construct a canonical baseline.

## Contact privacy baseline

Production currently has:
- No `public.get_order_contacts(uuid[])` function.
- The existing `contacts_read_customer_assigned_courier_admin` policy on `public.order_contacts`.

Therefore the privacy work in PR #58 and the per-staff visibility controls in PR #59 are not deployed to Production. PR #59 depends on the PR #58 RPC and direct-table privilege restrictions.

## Safe staging sequence

1. Build a canonical schema baseline from the verified Production schema dump and reconcile it with the 58-row migration ledger.
2. Resolve duplicate / alternate migration version prefixes by comparing SQL contents and resulting schema state; do not rename or replay migrations based only on filenames.
3. Restore the canonical baseline into the isolated test project only after review. Keep Production untouched.
4. Apply the contact-privacy migration from PR #58 in staging and verify role-based RPC results plus denied direct table reads.
5. Apply the Super Admin allowlist migration from PR #59 in staging and verify grants, revocations, role-change cleanup, and audit records.
6. Run Flutter and SQL checks, then perform authenticated runtime tests with customer, courier, operator, admin, and Super Admin accounts.
7. Only after all staging checks pass, prepare a separate Production deployment plan and obtain explicit approval before any Production migration.

## Current decision

Do not apply the branch's entire migration directory to the empty test project as-is. The migration ledger and filenames are not a safe one-to-one deployment manifest. No Production change is authorized by this audit.

## Additional schema-dump security finding

The schema-only dump was inspected directly. Its final default-privilege statements grant ALL on future public-schema tables, sequences, and functions to `anon`, `authenticated`, and `service_role`. This is broader than the intended least-privilege baseline and must not be copied blindly into staging.

Before any restore, prepare a reviewed staging-specific copy that:
- preserves the dump's explicit per-object grants and RLS definitions;
- omits or replaces the broad `ALTER DEFAULT PRIVILEGES ... GRANT ALL` statements;
- explicitly revokes default table, sequence, and function privileges from `anon`, `authenticated`, and `service_role` for objects created by `postgres`;
- adds only narrowly scoped grants required by verified application flows.

The Production dump also includes `pg_cron`, `pg_net`, `pg_stat_statements`, `pgcrypto`, `supabase_vault`, and `uuid-ossp`. The test project already has pgcrypto, supabase_vault, pg_net, pg_stat_statements, and uuid-ossp installed; pg_cron was not shown as installed. Do not blindly create platform-managed extensions or schemas; verify the supported extension setup and required jobs first.

This is a security-sensitive baseline change. No staging restore or default-privilege change has been run.

## Sanitized schema artifact validation

A schema-only SQL artifact was generated from the verified Production dump after removing exactly the nine broad default grants to `anon`, `authenticated`, and `service_role` for `postgres)-owned public tables, sequences, and functions.

- Output artifact: `nazar-express-staging-schema-sanitized.sql`
- SHA-256: `1bbf7f690eb552785d85476195df24f6e15a929f6fc0c4334e07da3f405f50d6`
- 20 public table definitions detected.
- 42 public function definitions detected.
- 21 RLS policy definitions detected.
- 20 public tables have RLS enabled in the dump.
- No top-level `COPY` or `INSERT INTO` data-loading statements detected.
- Exactly 9 broad default-grant statements removed; none remain.

This is a reviewed intermediate artifact, not an approved restore script. It has not been executed against staging. Before restore, extension statements and platform-managed schemas/objects must be reconciled with the target project's installed extensions. Explicit per-object grants and RLS definitions must be reviewed after import. The default-privilege preflight SQL is retained separately and has not been executed.
