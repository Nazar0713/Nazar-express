# Staging validation plan — Nazar Express

Date: 2026-12-31

## Current environment facts

- Production Supabase project: `gngzbkqmgmouelsvtjqo`; contains live application schema/data.
- Security Test project: `ehjrgbbswebiqfyuwbmm`; currently has no recorded migrations and no public application tables.
- Do not copy Production customer, order, auth, phone, or courier data into staging.
- Do not apply the active migration directory wholesale: Production migration registry and repository history have not yet been fully reconciled.

## Gate 0 — migration provenance

Before schema bootstrap:
1. Export the complete Production migration registry as version + name + statements.
2. Inventory every SQL file in the exact intended Git commit, not a moving branch name.
3. Match exact version IDs first.
4. For mismatched IDs, compare SQL bodies and resulting live definitions; filename similarity is not enough.
5. Label each registry entry as exact source recovered, equivalent source identified, or unresolved.
6. Do not mark migrations applied or invent replacement versions to hide gaps.
7. Keep recovered Production SQL in the archive folder; do not auto-run it.

Exit condition: every migration required for the selected baseline has trusted source and dependency order, with unresolved entries explicitly excluded and explained.

## Gate 1 — schema-only staging bootstrap

- Create a disposable baseline from reviewed SQL only.
- No Production data, Auth users, JWTs, service-role keys, or secrets.
- Use synthetic users and orders created only in staging.
- Record exact commit SHA and migration versions used.
- Verify schema, function signatures, grants, RLS policies, triggers, and indexes after bootstrap.

Exit condition: staging schema matches the intended baseline and all bootstrap steps are repeatable.

## Gate 2 — order-contact privacy

Test as each role: unauthenticated, customer owner, unrelated customer, assigned courier, unrelated courier, operator, supervisor, admin, super_admin.

Expected behavior:
- Unauthenticated request rejected.
- Customer owner and assigned courier can see permitted contact names.
- Unrelated customer/courier cannot retrieve the contact row.
- Operator/supervisor receive no phone values.
- Admin/super_admin receive phone values only for orders in their authorized scope.
- Deleted orders are excluded.
- More than 100 IDs are rejected.
- Direct table SELECT is denied after the privacy migration.
- Flutter list/detail screens render intentionally hidden phone values safely.

## Gate 3 — four-digit delivery confirmation

Test:
- Code request only for a valid eligible order.
- Exactly four numeric digits.
- Correct code succeeds once and completes only the assigned courier's order.
- Wrong code increments attempt count.
- Maximum attempts enforced.
- Expired code rejected.
- Replayed/previous code rejected.
- Another user's order rejected.
- Unassigned courier rejected.
- Direct completion without code rejected when code confirmation is required.
- Notification does not expose raw code to unintended recipients.
- Hash/secret handling follows the approved design.

## Gate 4 — application compatibility

- Install the Flutter build connected only to staging.
- Test customer and courier flows on separate synthetic accounts.
- Test staff roles separately.
- Confirm all RPC signatures match Flutter calls.
- Run Flutter analyze/tests and database regression SQL.
- Capture logs without personal data or secrets.

## Production rollout gate

No Production deployment until:
- All staging tests pass.
- A reviewed PR contains app and database changes that are compatible as one release.
- Backup/restore approach and rollback steps are documented.
- Explicit owner approval is obtained.
