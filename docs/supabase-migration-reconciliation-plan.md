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
