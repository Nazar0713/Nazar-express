# Production SECURITY DEFINER function audit — 2026-12-31

## Scope

Read-only review of the 21 public-schema SECURITY DEFINER functions that Supabase reports as executable by `authenticated`. This is a source/definition review, not a penetration test. No database changes were made.

## Common ACL and configuration result

For all 21 functions in the current advisor result:
- `authenticated` has EXECUTE.
- `anon` does not have EXECUTE.
- Each function has `search_path = ''`.
- Three helper functions additionally set `row_security = off`: `is_active_courier`, `is_approved_available_courier`, and `is_super_admin`. Their reviewed definitions use `auth.uid()` to scope the existence check.

The Supabase warning is therefore a review signal, not proof that all 21 functions are exploitable. Do not blanket-revoke EXECUTE; the app relies on authenticated RPCs.

## Functions reviewed

### Role-gated staff operations

- `admin_manage_order`: checks active staff membership; operator is limited to assignment; cancel/fail require admin or super_admin; assignment checks approved courier; writes audit log.
- `admin_set_courier_availability`: admin/super_admin only; requires approved status when setting available=true.
- `admin_set_courier_review`: admin/super_admin only; rejection also disables availability.
- `super_admin_manage_staff`: super_admin only; blocks self-change and changes to an existing super_admin.
- `super_admin_delete_order` and `super_admin_restore_order`: super_admin only; soft-delete/restore and audit.
- `super_admin_list_deleted_orders`: super_admin only; returns limited order-history fields.
- `admin_dashboard_summary`: checks staff membership before returning aggregate counts.

### User/courier operations

- `accept_order`: checks approved and available courier; only updates an unassigned pending order.
- `advance_delivery_status`: checks approved courier and assigned-courier ownership, but retains the no-code completion compatibility path described in the main Production security review.
- `create_order`: requires authenticated profile, rejects admin account, validates names/phones/addresses/weight.
- `customer_cancel_order`: checks that the caller owns the order and that it is still pending/assigned.
- `register_as_courier`: updates only the caller's profile, validates fields, sets review to pending for first-time enablement.
- `update_my_profile`: updates only the caller's profile and validates supplied fields.
- `get_my_admin_membership`: returns only the caller's membership.
- `has_staff_role`, `is_admin`, `is_super_admin`, `is_active_courier`, `is_approved_available_courier`: helper checks scoped to `auth.uid()`.

## Issue requiring follow-up

### `set_courier_availability(boolean)` does not check approval

The current function verifies authentication and that the caller's profile is a courier (or courier-enabled), then updates `is_available`. It does **not** check `courier_review = 'approved'` before allowing `p_available = true`.

A separate helper, `is_approved_available_courier()`, does require approval before accepting orders, so this finding does not by itself show that an unapproved courier can accept orders. However, the availability flag can become true for a pending/rejected courier, creating inconsistent state and potentially misleading admin/UI availability counts.

Recommended fix: make the self-service availability function reject `p_available = true` unless the caller is approved; also force availability false when review is pending/rejected if that matches product rules. Add tests for pending, rejected, approved, and disabled courier profiles. Do not deploy a patch to Production without a reviewed migration and staging tests.

## Release blockers still open

1. Delivery confirmation can still be bypassed by the Production compatibility path; resolve with a complete tested four-digit confirmation migration and matching app behavior.
2. Secure order-contact RPC is absent in Production; PR #52 must not be merged before its RPC migration is validated and rolled out in a coordinated release.
3. Leaked-password protection remains disabled; enable through reviewed Auth configuration change.

## Test and data safety

The separate Security Test project is blank. Production has live data (the table inventory showed nonzero rows), so do not clone Production data into the test project. Build only a schema-only disposable test baseline from verified migration sources.
