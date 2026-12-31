# Nazar Express — Production schema recovery inventory

Date: 2026-12-30
Branch: `backend/production-schema-catalog`
Status: read-only catalog inventory; NOT a restorable baseline migration.

## Safety boundary

- Source inspected: Production Supabase project, read-only catalog queries only.
- Target intended for later validation: `nazar_express_staging`.
- No application data, auth users, phone numbers, order records, Telegram identifiers, API keys, or secrets were exported.
- No DDL, DML, grants, RLS, function, extension, Auth, or Edge Function changes were made.
- Production was not modified.
- This document is evidence for schema recovery; it is not permission to apply SQL.

## Verified catalog counts

Production catalog inspection on 2026-12-30 returned:

| Object | Count |
|---|---:|
| Public base tables | 20 |
| Public tables with RLS enabled | 20 |
| Public RLS policies | 21 |
| Public non-internal triggers | 8 |
| Public functions | 42 |
| Public enum types | 3 |
| Recorded Supabase migrations | 58 |

The public tables observed are:

- `profiles`
- `orders`
- `order_contacts`
- `order_events`
- `delivery_codes`
- `notifications`
- `service_regions`
- `service_cities`
- `tariffs`
- `admin_memberships`
- `admin_audit_logs`
- `ai_agents`
- `ai_tasks`
- `ai_messages`
- `ai_task_results`
- `telegram_chat_links`
- `telegram_link_tokens`
- `telegram_processed_updates`
- `telegram_bot_sessions`
- `telegram_message_outbox`

Enum types observed:

- `app_role`: customer, courier, admin
- `courier_review_status`: pending, approved, rejected
- `order_status`: pending, assigned, picked_up, in_transit, awaiting_confirmation, completed, cancelled, failed

Installed extensions observed include pg_cron, pg_net, pgcrypto, pg_stat_statements, supabase_vault, uuid-ossp, and plpgsql. Extension installation/configuration must be checked separately before any restore.

## Access-control inventory

Read-only privilege inspection returned:

- 21 of the 42 public functions have EXECUTE granted to `authenticated`.
- All 42 have EXECUTE granted to `service_role`.
- 10 RLS-enabled tables have no client-facing policy: `ai_agents`, `ai_messages`, `ai_task_results`, `ai_tasks`, `delivery_codes`, `telegram_bot_sessions`, `telegram_chat_links`, `telegram_link_tokens`, `telegram_message_outbox`, and `telegram_processed_updates`. These appear intentionally service-only, but their exact grants and function pathways must be preserved and tested.
- `anon` has SELECT on one public table, `service_regions`; RLS still controls visible rows.
- `authenticated` has table-level privileges on 10 public tables; the exact per-table privilege matrix must be retained in the baseline.
- The Auth schema has an `on_auth_user_created` trigger on `auth.users` that calls `public.handle_new_user()`.

These are inventory findings, not a security approval. Do not copy ACLs blindly; verify each function and table against its intended caller.

## Staging comparison

Earlier read-only inspection of `nazar_express_staging` found:

- 0 public base tables
- 0 public RLS policies
- 0 public triggers
- 0 deployed Edge Functions
- 1 migration ledger entry

Therefore, applying the existing incremental migration sequence to the empty staging project is unsafe: many migrations depend on pre-existing tables, types, helper functions, and policies.

## Important behavior requiring explicit compatibility review

- Live database functions include both 4-digit delivery-code validation and a no-code courier completion path. Their relationship must be reviewed against the intended release behavior before staging is declared compatible.
- Existing production AI tables contain an older 7-agent registry. The 13-agent design must be introduced as a controlled follow-up migration, not by replacing or deleting existing AI records.
- Existing SQL migration history contains duplicate timestamp prefixes and naming/version mismatches. Migration ordering must be reconciled before a baseline is marked canonical.
- All function definitions, ACLs, RLS policies, trigger functions, Auth triggers, and private schemas still require full extraction and review.

## Remaining work before a baseline can be called complete

1. Extract every table definition, constraint, index, sequence/identity, default, and FK without selecting row data.
2. Extract and compare all 42 function definitions with repository migrations; capture complete EXECUTE ACLs.
3. Extract all 21 policies, 8 triggers, trigger-function definitions, table privileges, and Auth trigger wiring.
4. Reconcile the 58 production migration-ledger entries with repository migrations and open PR history.
5. Produce a deterministic baseline SQL migration in this branch.
6. Validate it in a disposable PostgreSQL/Supabase test environment first.
7. Only after a successful dry run, apply the reviewed baseline to the empty staging project and compare the resulting catalog to Production.

## Current decision

The Production schema is a viable read-only reference for reconstructing the missing baseline. The schema extraction is not yet complete, and no restore SQL has been applied. Do not merge this branch or deploy any migration until the dry-run and security checks pass.


## Follow-up read-only verification — 2026-12-31

- The currently connected Supabase Production project remains active; no writes were issued.
- The currently connected separate project **Nazar Express Security Test** is active but still has 0 public tables and 0 recorded migrations. This is a separate project from the older staging reference in earlier notes; project IDs must not be conflated.
- Production table metadata extraction confirmed all 20 public tables have RLS enabled and captured column types, nullability, defaults, constraints, indexes, policy expressions and table triggers without selecting application rows.
- Function ACL inspection confirmed 42 public functions, all owned by postgres; 21 have authenticated EXECUTE and all 42 have service_role EXECUTE.
- public.handle_new_user() is SECURITY DEFINER and its live function configuration is search_path=public. This requires explicit review and a staging-only hardening test. It has not been changed.
- The live Production function inventory does not contain public.get_order_contacts(uuid[]); PR #18's contact privacy RPC is therefore not deployed to Production according to this catalog check.
- The Auth trigger on_auth_user_created still invokes public.handle_new_user().

The duplicate migration version collision was also confirmed in the repository: both 20261221150000_restrict_direct_order_inserts.sql and 20261221150000_super_admin_order_history_soft_delete.sql use the same timestamp prefix. Do not rename either file or alter migration history until the Production ledger and all branch dependencies are reconciled.

This follow-up remains read-only. It does not make the schema a restorable baseline: complete function bodies, grants, all trigger-function bodies, Auth dependencies, private schemas, and deterministic migration history still need extraction and review.

## Follow-up security and migration reconciliation — 2026-12-31

### Live SECURITY DEFINER review

A fresh Supabase security lint check returned:
- 21 warnings for public SECURITY DEFINER functions executable by authenticated.
- 0 of the 42 public SECURITY DEFINER functions are executable by anon.
- All 42 public functions are executable by service_role.
- The 21 authenticated-callable functions include both intended user RPCs and administrative RPCs. This warning must not be "fixed" by blanket revocation: each function must be mapped to an app call site and tested with customer, courier, operator, admin and super_admin roles. Administrative functions already contain role checks, but the full authorization matrix still needs negative tests.
- Most public SECURITY DEFINER functions have an empty pinned search_path. public.handle_new_user() remains the exception with search_path=public and is invoked by auth.users trigger on_auth_user_created. Review and test a hardened search_path using fully qualified names before any deployment.
- Public triggers are present on orders, service_cities, service_regions and tariffs. Trigger bodies and their caller/privilege effects remain part of the restore validation.

### Delivery confirmation compatibility risk

The live Production public.advance_delivery_status() currently accepts awaiting_confirmation and maps that legacy request to completed without checking a receiver code. The live public.confirm_delivery_code(uuid,text) exists but its EXECUTE privilege is not granted to authenticated; it is service_role-only. This is consistent with a temporary compatibility mode, but it means receiver-code confirmation is not the active client completion path in the live catalog. The historical migrations in the repository show repeated toggles between no-code completion and code-based confirmation. Do not re-enable code enforcement or revoke the legacy path until the mobile app version and customer/receiver confirmation UX are verified end-to-end.

### Migration history reconciliation

The live Supabase migration ledger contains 58 entries. Repository migration filenames must be compared by their 14-digit version prefixes, not by descriptive names. The repository contains a duplicate timestamp prefix for:
- 20261221150000_restrict_direct_order_inserts.sql
- 20261221150000_super_admin_order_history_soft_delete.sql

The database ledger instead records two soft-delete-related entries at versions 20261221112222 and 20261221112306, while the repository filenames currently use the duplicated 20261221150000 prefix. This is a concrete ledger/repository naming and ordering mismatch. Do not rename files, insert migration-history rows, or run a repair migration until all 58 ledger entries and repository files have been reconciled and a clean disposable restore has passed.

### Current gate

No Production or Security Test database writes were performed in this follow-up. The next implementation gate is to finish a full migration-ledger/file reconciliation and produce a reviewable schema baseline. The current evidence is not sufficient to apply migrations to the empty Security Test project safely.

### Quantified repository/ledger comparison

The follow-up comparison used the migration `name` field against the filename suffix (after the 14-digit version prefix), because some historical filenames contain a second timestamp inside the suffix. Result:
- Production ledger: 58 entries.
- Repository branch: 43 migration files.
- Matched by migration name: 39.
- Ledger entries with no same-named repository file: 19.
- Repository files whose suffix is not present in the Production ledger: 5.
- Duplicate repository version prefixes: 20261221150000 (two files) and 20261221160000 (two files).

Unmatched Production ledger entries:
- `20261220143530_require_approved_courier_for_order_actions`
- `20261220143724_require_approved_courier_for_admin_activation`
- `20261220144008_require_approved_courier_for_delivery_progress`
- `20261220170401_notify_only_approved_available_couriers`
- `20261220170510_require_delivery_code_for_completion`
- `20261220171344_add_delivery_confirmation_code_request`
- `20261220173053_grant_customer_delivery_confirmation_rpc`
- `20261220173353_change_delivery_code_to_four_digits`
- `20261222193741_create_nazar_express_ai_team`
- `20261225143650_restore_four_digit_delivery_code`
- `20261225143838_align_four_digit_confirmation_validation`
- `20261225144202_temporarily_disable_courier_confirmation_codes`
- `20261225144233_support_legacy_app_no_code_delivery_completion`
- `20261225172152_20261225180000_telegram_account_linking`
- `20261225172157_20261225210000_telegram_webhook_idempotency`
- `20261225172203_20261226090000_telegram_logistics_bot`
- `20261225172208_20261226100000_telegram_message_outbox`
- `20261225190231_telegram_webhook_retry_recovery_and_trigger_permissions`
- `20261225190311_preserve_customer_role_for_telegram_couriers`

Repository migration files not represented by a same-named Production ledger entry:
- `20261221120000_restore_secure_delivery_confirmation.sql`
- `20261221130000_align_courier_visibility_and_notifications.sql`
- `20261221170000_create_profile_and_order_notification_triggers.sql`
- `20261227170000_restrict_order_contact_phone_access.sql`
- `20261227180000_sync_verified_auth_phone_to_profile.sql`

This comparison is name-based evidence only; it does not prove SQL equivalence. Each unmatched file/ledger item must be traced to its PR, branch history, and actual live catalog effects before constructing the canonical baseline.

## Draft PR compatibility review — 2026-12-31

### PR #52 — order contact RPC

- PR #52 changes Flutter reads from direct `order_contacts` table SELECT to `get_order_contacts(uuid[])`.
- The Production catalog does not currently contain this RPC, and the PR is still Draft. If the app change is shipped before the matching database migration, order contact reads will fail. Keep the app and DB rollout paired.
- The proposed RPC returns names to order participants and masks phone numbers unless the caller is super_admin/admin. This behavior needs role-based tests on the restored staging schema.

### PR #53 — four-digit customer delivery-code preference

The draft introduces a per-customer preference, database enforcement trigger, redelivery invalidation and Vault-backed HMAC storage. The direction is useful, but the following are still release blockers:

1. The current migration still writes the raw four-digit code into `notifications.body`. The HMAC digest does not protect this plaintext copy. The PR's own `DELIVERY_CODE_PLAINTEXT_NOTIFICATION_REVIEW.md` correctly identifies this issue, but the migration patch has not yet implemented the encrypted customer-only retrieval design.
2. The draft's SQL parser workflow checks syntax only. It does not execute the migrations or validate Vault access, RLS, trigger behavior, RPC privileges, or end-to-end mobile flows.
3. The HMAC migration must be tested against legacy SHA-256 rows, expiry, attempt limits, replay, missing Vault secret, and redelivery. Existing rows must not be silently reinterpreted.
4. The app reads `requires_delivery_code` directly from `profiles`; confirm that the current profile SELECT policy/column grants permit this field and that users cannot update other users' preference.
5. PR #53 remains Draft and its four new migrations are not present in the current Production ledger. Do not deploy them until the plaintext notification issue and staging integration tests are complete.

No PR was merged, and no database was changed as part of this review.

### CI scope clarification for PR #53

The latest PR #53 commit has successful `analyze-and-test` and `parse-migrations` checks. However, inspection of the workflow shows the parser's file list includes the preference, enforcement and redelivery migrations, but omits `20261231150000_delivery_code_hmac_vault.sql`. Therefore, the green parser check does **not** establish that the HMAC/Vault migration parses. Add that fourth file to the parser workflow and rerun CI before treating SQL syntax validation as complete.

PR #52's latest `analyze-and-test` check also completed successfully. This validates the Flutter change only; it does not make the absent Production RPC available. Both PRs remain Draft.

### Follow-up CI correction

The parser workflow on PR #53 was updated in its feature branch to include the fourth HMAC/Vault migration in both the path filter and the SQL parser file list. Commit: `a440abbe32e899cfd8b86d21db525bba382feccf`. The workflow is active, but no check run for this new commit was visible at the time of this inventory update; its syntax validation remains pending until GitHub Actions reports a completed run.
