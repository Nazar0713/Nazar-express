# Supabase migration reconciliation plan

## Scope and safety

This is an audit and remediation plan only. It does not apply SQL, rename migration files, edit remote migration history, or change the Production Supabase project. All future repository work must remain on `security/phase1-ci-regression-tests` until separately reviewed.

## Verified inventory (2026-12-26)

- Local repository contains 40 migration SQL files.
- Supabase remote migration history contains 58 records.
- Two local timestamp prefixes are duplicated:
  - `20261221150000`: `restrict_direct_order_inserts` and `super_admin_order_history_soft_delete`.
  - `20261221160000`: `align_profile_phone_validation` and `super_admin_restore_deleted_orders`.
- Two local migration names do not appear in the remote history:
  - `restore_secure_delivery_confirmation` (local version `20261221120000`).
  - `align_courier_visibility_and_notifications` (local version `20261221130000`).
- Nineteen remote migration names have no matching local filename/name in the current repository snapshot.
- Seven local entries have a matching remote migration name but a different version prefix.
- Remote history contains `super_admin_order_history_soft_delete` twice, under versions `20261221112222` and `20261221112306`.
- The current static CI check correctly fails on duplicate local migration prefixes; no migration SQL was changed to silence it.

## Risk assessment

**High risk — do not run migrations or repair history yet.** The local migration directory and remote migration ledger are not a one-to-one match. A blind rename, replay, `migration repair`, or schema push could cause already-applied DDL to be replayed, skip required changes, or make the local ledger misleading.

The two local-only migrations may be unapplied, superseded, or represented remotely under another name/version. The current evidence does not establish which. Likewise, the duplicate remote name does not prove that the two remote entries are identical or harmless.

## Reconciliation sequence

1. **Freeze migration writes.** Do not run `db push`, `migration up`, `migration repair`, or apply SQL while the mismatch remains unresolved.
2. **Recover source history.** Inspect Git commit history and all branches/tags for the 19 remote-only migration SQL files and the original versions of the seven mismatched files. Preserve exact SQL and original commit metadata; do not reconstruct SQL from migration names alone.
3. **Build a mapping ledger.** For every local file and every remote version, record: remote version, remote name, local path, Git blob SHA, commit introducing it, whether its SQL is equivalent, and evidence for applied status.
4. **Review duplicate remote entry.** Retrieve the original SQL/commit evidence for both `super_admin_order_history_soft_delete` versions and compare their contents and effects. Do not delete either ledger row merely because the names match.
5. **Resolve local-only files.** Determine whether each was intentionally superseded, accidentally omitted from deployment, or applied under a different remote version. Review SQL dependencies and current schema before deciding.
6. **Propose repository-only correction.** After the mapping is complete, create a separate branch/PR with the smallest safe change. Do not alter timestamps of migrations known to be applied. If a corrective migration is needed, give it a new unique version and make it forward-only and idempotent where appropriate.
7. **Validate in an isolated staging Supabase project.** Restore a disposable database, apply the reconciled migration set from a clean baseline, compare schema/function/policy/index state, and run application regression tests. This requires a separate staging project and explicit approval before any writes to it.
8. **Production rollout requires separate approval.** Only after review of the mapping, staging results, backup/rollback plan, and exact SQL should a production change be proposed. No such approval is included in the current scope.

## Exit criteria

- Every remote migration version is mapped to an exact source file or has a documented, evidence-backed explanation.
- Every local migration is classified as deployed, intentionally superseded, or pending.
- No duplicate local version prefixes remain in the canonical migration directory.
- A clean staging replay and schema diff pass.
- Regression tests pass for order creation, courier acceptance/progress, delivery confirmation, admin soft-delete/restore, profile phone validation, and Telegram workflows.
- Production remains untouched until separately authorized.

## Current decision

**Blocked pending source-history recovery and mapping.** The next safe action is read-only Git history investigation. No migration rename, SQL execution, ledger repair, PR merge, or Production Supabase change is authorized by this plan.


## Additional source-history findings (2026-12-26)

### Four remote-only delivery-code migrations

The following four SQL files were found in both `feature/telegram-logistics-bot` and `feature/telegram-only-logistics-v1`; their blob SHAs also match `feature/logistics-marketplace-foundation` exactly:

| Remote version | Migration name | Git blob SHA |
|---|---|---|
| `20261225143650` | `restore_four_digit_delivery_code` | `1d4be0d533d5723f89b36c06506bfe349fa49385` |
| `20261225143838` | `align_four_digit_confirmation_validation` | `708d010d0277ecb4483710b8a98bfd91bb0aa472` |
| `20261225144202` | `temporarily_disable_courier_confirmation_codes` | `9f77cf904cf4c1bc17c44112562b514e5612fd27` |
| `20261225144233` | `support_legacy_app_no_code_delivery_completion` | `d36c16b8a9d5aa3851af1af7013d414862996979` |

The exact SQL contents are identical across those three branches. Their introducing commit SHA and parent history have not yet been established. These files are not present on `security/phase1-ci-regression-tests` and are not in the current main migration directory.

The SQL sequence ends with a temporary no-code completion path. It disables the confirmation RPCs and allows the assigned, approved courier to complete delivery without recipient confirmation. The compatibility migration maps legacy `awaiting_confirmation` requests to `completed`. This is a material business/security behavior change, not a harmless filename reconciliation. Do not copy these migrations into main as a group without an explicit product decision and end-to-end app compatibility review.

### Remaining remote-only migrations

The other 15 remote-only migration files were not found at their expected paths in the feature, Telegram, delivery-fix, or security branches inspected so far. The default-branch commit search also did not identify commits adding those SQL files. This is a bounded search result, not proof that the files do not exist in any uninspected ref, deleted branch, fork, or external backup.

The 15 unresolved remote entries are:

- `20261220143530_require_approved_courier_for_order_actions`
- `20261220143724_require_approved_courier_for_admin_activation`
- `20261220144008_require_approved_courier_for_delivery_progress`
- `20261220170401_notify_only_approved_available_couriers`
- `20261220170510_require_delivery_code_for_completion`
- `20261220171344_add_delivery_confirmation_code_request`
- `20261220173053_grant_customer_delivery_confirmation_rpc`
- `20261220173353_change_delivery_code_to_four_digits`
- `20261222193741_create_nazar_express_ai_team`
- `20261225172152_20261225180000_telegram_account_linking`
- `20261225172157_20261225210000_telegram_webhook_idempotency`
- `20261225172203_20261226090000_telegram_logistics_bot`
- `20261225172208_20261226100000_telegram_message_outbox`
- `20261225190231_telegram_webhook_retry_recovery_and_trigger_permissions`
- `20261225190311_preserve_customer_role_for_telegram_couriers`

The Supabase migration-history API confirms these 15 version/name records are applied in the remote ledger, but it does not provide their original SQL bodies. The Supabase project currently reports no development branches. No staging database is available in this project for replay testing.

### Git history recovered from the default branch

The default-branch commit history confirms that the 2026-12-19 migration set was added in a bulk commit titled `Align Supabase migration files with applied database history`. Later commits added or changed several local migration files. It also confirms two distinct commits wrote the same local filename `20261220100000_temporarily_disable_delivery_confirmation_codes.sql`, so this file's current content alone is not sufficient evidence of the exact historical sequence.

The following local/remote version mismatches remain especially important:
- `temporarily_disable_delivery_confirmation_codes`: local `20261220100000`, remote `20261220055115`
- `restrict_notification_updates_to_read_flag`: local `20261220120000`, remote `20261220065402`
- `harden_customer_order_creation`: local `20261221140000`, remote `20261221101420`
- `restrict_direct_order_inserts`: local `20261221150000`, remote `20261221102346`
- `super_admin_order_history_soft_delete`: local `20261221150000`, remote `20261221112222` and `20261221112306`
- `align_profile_phone_validation`: local `20261221160000`, remote `20261221110043`
- `super_admin_restore_deleted_orders`: local `20261221160000`, remote `20261221114824`

### Updated decision

**Still blocked.** Four remote-only files now have exact SQL source copies identified in feature branches, but their introducing commits and all 15 other remote-only SQL bodies remain unresolved. The four recovered files are behaviorally significant and include a no-code delivery-completion mode. Do not rename files, change migration history, apply SQL, or merge to main based on this partial evidence.
