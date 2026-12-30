# Production / repository reconciliation report

Date: 2026-12-31

## Scope and evidence

Read-only inspection of Production project `gngzbkqmgmouelsvtjqo`, the GitHub branch
`test/security-pr18-phone-privacy`, and the separate test project
`ehjrgbbswebiqfyuwbmm`.

## Migration inventory

- Production `supabase_migrations.schema_migrations`: 58 records.
- Test branch `supabase/migrations`: 44 SQL files.
- 31 Production records have a file with the same version prefix in the test branch.
- The other 27 Production records have exact recorded SQL archived in this directory.
- Several files have different timestamps from their Production records. SQL equality
  or a similar filename must be checked before treating them as equivalent.
- Two Production records named `super_admin_order_history_soft_delete` have different
  version IDs and different SQL bodies. Preserve both records; do not collapse them.

## Confirmed runtime mismatch: delivery confirmation

Production function privilege inspection showed:

| Function | anon EXECUTE | authenticated EXECUTE |
|---|---:|---:|
| `request_delivery_confirmation(uuid)` | false | false |
| `confirm_delivery_code(uuid,text)` | false | false |
| `complete_delivery_without_code(uuid)` | function not found | function not found |

The current Flutter source in `mobile/lib/main.dart` calls all three RPC names:
`request_delivery_confirmation`, `confirm_delivery_code`, and
`complete_delivery_without_code`.

The test-branch migration
`20261226130000_customer_delivery_code_preference.sql` defines these functions,
grants execution to `authenticated`, and adds `requires_delivery_code` columns
to `profiles` and `orders`. Prior read-only Production schema inspection found
those columns absent. Therefore this migration is not represented in the current
Production schema state, despite being present in the repository branch.

This is a release-blocking mismatch for the current app's delivery-code preference
and confirmation flows. Do not repair by granting isolated EXECUTE permissions:
the missing columns and missing function implementation show that a complete,
reviewed schema migration is required.

## Other observed checks

- The separate test project has zero public base tables; it is currently empty.
- The SQL CI workflow parses only `supabase/migrations/*.sql`; it does not parse
  `supabase/recovered_migrations/*.sql`.
- PR #33 remains open and Draft; `merged_at` is null.
- No SQL from the archive has been applied to the test or Production project.

## Safe next steps

1. Reconcile all 58 Production records against the 44 active branch files and 27
   archived SQL files by SQL body and dependency, not filename alone.
2. Identify the correct baseline schema and any non-migration SQL that was run manually.
3. Build a clean, ordered bootstrap plan for the empty test project, including
   duplicate/re-versioned migrations and required extensions/enums/tables.
4. Add CI parsing for the archive as a separate validation job; parsing alone is
   syntax validation, not proof of safe execution.
5. Apply only to the separate test project after review; run role/RLS/RPC tests there.
6. Only after test sign-off should a separately approved Production deployment plan
   be prepared.

## Safety boundary

This report is documentation only. No Production or test database schema was changed.
Do not merge PR #33, apply archived migrations, or modify Production grants/schema
without an explicit, reviewed deployment approval.
