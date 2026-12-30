# Production SECURITY DEFINER function audit — 2026-12-31

## Scope

Read-only review of the 21 public-schema SECURITY DEFINER functions flagged by Supabase. This is a source/definition review, not a penetration test. No database changes were made.

## Common ACL and configuration result

For all 21 functions in the current advisor result:
- `authenticated` has EXECUTE.
- `anon` does not have EXECUTE.
- Each function pins `search_path = ''`.
- Three helper functions also set `row_security = off`: `is_active_courier`, `is_approved_available_courier`, and `is_super_admin`. Their reviewed definitions scope existence checks to `auth.uid()`.

The advisor warning is a review signal, not proof that every function is exploitable. Do not blanket-revoke EXECUTE; the app relies on authenticated RPCs.

## Functions reviewed

### Staff operations

- `admin_manage_order`: checks active staff membership; operator is limited to assignment; cancel/fail require admin or super_admin; assignment checks approved courier; writes audit log.
- `admin_set_courier_availability`: admin/super_admin only; requires approval when setting available=true.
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

## Courier availability: intentional pre-approval behavior

The current `set_courier_availability(boolean)` lets a registered courier toggle availability before administrator review. This is explicitly documented in migration `20261221130000_align_courier_visibility_and_notifications.sql`: registered couriers may browse open orders before approval, but order acceptance and delivery transitions remain approval-gated.

Therefore, the missing approval check in this function is **not confirmed as an authorization bypass**. `accept_order` independently calls `is_approved_available_courier()`, and delivery status updates also check approval. Changing this behavior would alter the product rule and should not be done without the product owner's decision.

A UX/reporting check is still worthwhile: confirm the admin dashboard and courier UI distinguish “available to view orders” from “approved to accept orders”, so pending couriers are not presented as eligible to take deliveries.

## Release blockers still open

1. Delivery confirmation can still be bypassed by the Production compatibility path; resolve with a complete tested four-digit confirmation migration and matching app behavior.
2. Secure order-contact RPC is absent in Production; PR #52 must not be merged before its RPC migration is validated and rolled out in a coordinated release.
3. Leaked-password protection remains disabled; enable through reviewed Auth configuration change.

## Test and data safety

The separate Security Test project is blank. Do not copy Production customer/auth data into it. Build only a schema-only disposable test baseline from verified migration sources.
