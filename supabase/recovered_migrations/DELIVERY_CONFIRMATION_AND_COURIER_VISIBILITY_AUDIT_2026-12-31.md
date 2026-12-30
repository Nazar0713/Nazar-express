# Delivery confirmation and courier visibility audit — 2026-12-31

## Scope
Read-only inspection of the live Production Supabase project and the current `main` Flutter source. No database or application changes were made.

## Findings

### 1. Flutter confirmation dialog is still 8-character
In `mobile/lib/main.dart`, `confirmDelivery()` limits input to 8 characters and labels it as an 8-character recipient code (example `1A2B3C4D`). It calls `confirm_delivery_code(p_order_id, p_code)`.

The live Production `confirm_delivery_code(uuid,text)` function validates exactly four numeric digits. The Flutter UI and Production RPC therefore disagree on the accepted code format.

### 2. Authenticated users cannot execute the confirmation RPC
Live function privilege inspection showed `confirm_delivery_code` exists but `authenticated` does not have EXECUTE. The Flutter call will fail at the database permission boundary for normal signed-in users.

### 3. No code-generation RPC call in the Flutter source
The inspected `main.dart` contains a call to `confirm_delivery_code`, but no call to `request_delivery_confirmation`. Production has the request function, but authenticated EXECUTE is not granted. The inspected Flutter flow therefore does not demonstrate a working path that generates and delivers the code before the courier asks the recipient for it.

### 4. Separate status path can bypass code confirmation
For an assigned courier whose order is `in_transit`, the UI offers “Qabul qiluvchiga topshirildi” and calls `advance_delivery_status(..., 'awaiting_confirmation')`. The UI then offers a separate code-entry action only after the status becomes `awaiting_confirmation`.

The live Production `advance_delivery_status` has a compatibility path that can convert `awaiting_confirmation` to `completed` without checking a code. It also permits direct completion from `in_transit` according to the inspected runtime definition. This conflicts with a strict “four-digit code required to complete” policy.

### 5. Courier order visibility and notification scope
The live `orders_read_customer_assigned_admin_or_open_feed` SELECT policy exposes pending, unassigned orders to authenticated users for whom `is_active_courier()` returns true. The inspected helper checks courier role/enabled and availability, but not approval status. Separately, `accept_order` checks `is_approved_available_courier()`, so visibility does not itself permit assignment.

The live trigger `orders_notify_active_couriers` fires after INSERT when the new order is pending and calls `notify_active_couriers_new_order()`. The inspected function targets registered couriers without filtering for approval or availability. This may notify pending or unavailable couriers; acceptance remains separately gated.

### 6. Order-contact RLS policy remains in Production
The live `order_contacts` SELECT policy permits customer, assigned courier, or admin reads when the parent order is not soft-deleted. The table also has authenticated SELECT privilege. The proposed `get_order_contacts` RPC is not present in Production. The privacy change in PR #52 is therefore not deployed.

## Recommended safe remediation sequence
1. Keep Production unchanged while staging is prepared.
2. Restore a verified schema-only baseline into the separate test project; do not replay the current migration directory blindly.
3. In staging, implement one consistent four-digit flow: generate code, deliver it to the customer through an approved channel, verify it, and only then complete the order.
4. Remove or block every no-code completion path, including compatibility branches, and add tests proving direct completion is rejected.
5. Align Flutter UI to exactly four numeric digits and connect the code-generation step.
6. Grant only the minimum required RPC execution rights after ownership, authorization, expiry, retry-limit, and order-state checks are tested.
7. Test courier visibility, notification recipients, and acceptance separately for pending, approved, rejected, unavailable, and active couriers.
8. Test the order-contact RPC and role-based phone masking before considering PR #52 for merge.

## Safety status
- Production database: read only during this audit; no schema or data changes.
- Separate test project: still has no restored baseline.
- PR #52: remains Draft/open/unmerged.
- This report is an audit record, not approval to apply migrations or deploy changes.
