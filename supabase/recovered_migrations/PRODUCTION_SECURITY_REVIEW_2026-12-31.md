# Production security review — 2026-12-31

## Scope and safety

Read-only review of Production project `gngzbkqmgmouelsvtjqo`. No schema, data, Auth settings, or permissions were changed. The separate Security Test project `ehjrgbbswebiqfyuwbmm` remains empty (no public tables and no recorded migrations). Do not apply migrations to Production or the empty test project until the migration history is reconciled.

## Supabase security findings

Supabase Security Advisor currently reports:
- `auth_leaked_password_protection`: leaked-password protection is disabled.
- 21 `SECURITY DEFINER` functions executable by `authenticated`.

The function warning is not, by itself, proof of an authorization bypass. The sampled definitions reviewed here pin `search_path` to an empty value and contain role/ownership checks:
- `admin_manage_order`: requires active super_admin/admin/operator membership; cancel/fail limited to super_admin/admin; courier assignment requires approved courier.
- `admin_set_courier_availability` and `admin_set_courier_review`: require super_admin/admin membership.
- `super_admin_manage_staff`, `super_admin_delete_order`, `super_admin_restore_order`: require super-admin membership.
- `accept_order`: requires an approved, available courier.
- `advance_delivery_status`: requires an approved courier and the assigned courier.

This is a sample review, not a complete audit of all 21 functions. Each function still needs a separate authorization and data-access review. Do not blanket-revoke EXECUTE: the Flutter app depends on authenticated RPCs.

## Confirmed delivery-code concern

The current Production `advance_delivery_status` implementation contains a backward-compatibility path that maps `awaiting_confirmation` directly to `completed`, and its completion branch explicitly records that the order was completed without a code. It also permits the assigned approved courier to transition from `in_transit` to `completed` directly.

This conflicts with the intended four-digit customer delivery confirmation flow. Production also lacks the `complete_delivery_without_code(uuid)` RPC expected by the current Flutter client, while `request_delivery_confirmation(uuid)` and `confirm_delivery_code(uuid,text)` are not executable by authenticated users in the inspected privilege state. Treat delivery confirmation as a release blocker until the app and reviewed database migration are aligned and tested together.

Do not fix this by granting EXECUTE in isolation. Review and test the complete delivery-code schema/function migration, its attempt limits, expiry, code storage, and notification handling first.

## Secure order-contact RPC

PR #52 changes Flutter order-contact reads to call `get_order_contacts(uuid[])` instead of directly selecting `order_contacts`. CI for commit `3a7a5bcbe507341f992abf4c911798b62bc0092f` completed successfully, including Dart analysis and Flutter tests.

The Production database does not currently have `get_order_contacts(uuid[])`. The main-branch migration `20261227170000_restrict_order_contact_phone_access.sql` creates it and revokes direct table access. Do not apply that migration until PR #52 is validated against a staging database with the RPC installed. Applying the privacy migration first would break the current Flutter direct-table reads.

## Next safe steps

1. Reconcile all 58 Production migration registry entries against active and recovered SQL files; do not infer missing migrations from version-prefix differences alone.
2. Build a disposable test schema from a verified migration sequence, without copying Production customer/auth data.
3. Validate `get_order_contacts` for customer, assigned courier, operator/supervisor, admin, and unauthenticated contexts.
4. Validate delivery-code issue, expiry, retry limits, successful confirmation, replay, and direct-completion rejection.
5. Only after these pass, prepare a reviewed PR and a separate Production rollout plan. No Production migration is authorized by this report.
