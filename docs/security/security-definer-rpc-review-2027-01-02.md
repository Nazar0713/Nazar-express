# SECURITY DEFINER RPC review — 2027-01-02

## Scope

Read-only review of PostgreSQL function metadata and definitions in Production project `gngzbkqmgmouelsvtjqo`. No data rows, credentials, or secret values were read. No SQL writes or migrations were executed.

## Inventory and grants

- Total public SECURITY DEFINER functions: **43**.
- Executable by `authenticated`: **22**.
- Executable by `anon`: **0**.
- Remaining functions are not executable by authenticated/anon and are service-role or trigger-oriented under the inspected grants.
- The 22 authenticated-callable functions all have `search_path = ''`.
- One trigger function, `handle_new_user()`, uses `search_path=public`; it is not authenticated-callable, but should be reviewed separately because it is SECURITY DEFINER.

This resolves the Security Advisor finding precisely: 22 authenticated-executable SECURITY DEFINER functions exist, but that count alone is not proof of a vulnerability. Each function's internal authorization and ownership checks must be evaluated.

## Function-by-function review

### Role-gated administration

- `admin_dashboard_summary()`: requires an authenticated user with active super_admin/admin/operator/supervisor membership; returns aggregate counts only.
- `admin_manage_order(...)`: requires active super_admin/admin/operator; operator is explicitly blocked from cancel/fail; assignment requires an approved courier; row lock and audit events are used. **The requested operator-cannot-cancel rule is enforced.**
- `admin_set_courier_availability(...)`: requires admin/super_admin, validates courier profile and approved status before enabling, locks profile, writes audit.
- `admin_set_courier_review(...)`: requires admin/super_admin, validates status and target courier, locks profile, writes audit.
- `super_admin_delete_order(...)`, `super_admin_restore_order(...)`, `super_admin_list_deleted_orders()`: each checks active super_admin; soft-delete/restore actions are audited.
- `super_admin_manage_staff(...)`: checks active super_admin, blocks self-modification and changing an existing super_admin, validates target profile and writes audit.
- `get_my_admin_membership()`: only returns the caller's own membership.
- `has_staff_role(text[])`, `is_admin()`, `is_super_admin()`: evaluate the caller's own membership, not a caller-supplied target user. `is_admin()` includes operator and supervisor, so callers must not use it as an admin-only permission check.

### Customer and courier operations

- `create_order(...)`: requires auth, a profile, blocks admin accounts, validates fields and weight, and writes the caller as customer. It does not accept a transport-mode parameter in this signature; inspect the current app/other order path before treating mode selection as fully supported.
- `create_priced_order(...)`: looks up an active tariff then delegates order creation to `create_order`, which performs authentication/ownership checks. Tariff rows are currently empty, so this path cannot price orders until tariffs are configured.
- `customer_cancel_order(uuid)`: requires auth and exact customer ownership; only pending/assigned orders can be cancelled.
- `accept_order(uuid)`: requires approved/available courier and atomically assigns only an unassigned pending order.
- `advance_delivery_status(uuid, order_status)`: requires an approved courier and exact assigned-courier ownership; locks the order and checks allowed state transitions. **Critical functional/security gap:** the current function maps `awaiting_confirmation` to `completed` and also allows `in_transit -> completed` without checking a delivery code. Its own comment calls this a temporary no-code compatibility path. This bypasses the intended 4-digit customer-controlled confirmation requirement whenever the function is called by the assigned courier.
- `set_courier_availability(boolean)`: requires auth and a courier-enabled profile, but does not itself require `courier_review='approved'` before setting `is_available=true`. The separate approved-courier predicate prevents this user from passing approved/available checks, but the inconsistent state is unnecessary and should be tightened.
- `register_as_courier(...)`: requires auth, blocks admin profiles, validates input and sets new applications to pending/unavailable.
- `update_my_profile(...)`: requires auth and updates only the caller's profile.

### Telegram / internal functions

Telegram outbox/update claim/complete/fail functions, link-token consumption, Telegram bot actions, and secret retrieval are not executable by authenticated or anon roles in the inspected grants; they are service-role/trigger oriented. Keep them unavailable to public client roles. Their Edge Function callers and secret handling need separate integration tests.

## Findings and priority

1. **High — delivery completion bypasses 4-digit confirmation.** Remove the compatibility path that allows courier completion without code when the customer has enabled confirmation. Enforce server-side policy using the order's stored confirmation snapshot; if code is enabled, completion must go through a dedicated verified-code RPC. Do not rely on Flutter UI hiding the bypass. The current `confirm_delivery_code` uses SHA-256 for a 4-digit code; migrate to keyed HMAC with a dedicated versioned Vault secret, attempt limit, expiry, fail-closed behavior, and rotation tests before enabling.
2. **Medium — courier availability state inconsistency.** `set_courier_availability(true)` should reject unless the caller is approved. Although the approved-courier predicate blocks dispatch for pending/rejected couriers, storing `is_available=true` is confusing and can leak into dashboards.
3. **Medium — SECURITY DEFINER trigger function search_path.** Review `handle_new_user()` and change to an empty search_path with fully-qualified references if safe. Do not change it without a regression test for auth user creation.
4. **Review — leaked-password protection disabled.** Enable through the Auth dashboard/configuration only after a controlled staging verification and user approval.
5. **Review — role semantics.** `is_admin()` includes operator and supervisor. Ensure admin-only actions call explicit role checks rather than relying on this broad helper.

## Positive controls confirmed

- No public/anon execution grants on the 43 SECURITY DEFINER functions.
- Authenticated-executable functions use an empty search_path.
- Operator cannot cancel/fail orders through `admin_manage_order`.
- Admin order assignment requires an approved courier.
- Customer cancellation checks exact ownership.
- Courier status changes check exact assigned courier and allowed transitions, but completion's no-code compatibility path remains a high-priority gap.

## Decision

Do not apply a Production migration. Do not make any schema change in staging until the baseline and its exact function definitions are reviewed. The delivery-code bypass should be fixed in the reviewed branch and tested before the 4-digit feature is enabled.
