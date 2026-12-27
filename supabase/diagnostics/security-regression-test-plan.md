# Security regression test plan

**Scope:** run only against a disposable Supabase development branch. Do not run these checks against production.

## 1. Contact-number privacy

Test with a customer account, an assigned courier account, and an administrator account.

- Selecting `order_id, sender_name, recipient_name` from `public.order_contacts` succeeds for an authorized order participant.
- Selecting `sender_phone` or `recipient_phone` directly as `authenticated` fails with a permission error.
- `admin_get_order_contact_details(order_id)` returns both phone numbers for `super_admin`, `admin`, `operator` and `supervisor` only.
- The same RPC rejects customer and courier sessions with SQLSTATE `42501`; anonymous execution is denied.
- The customer/courier mobile order list displays sender/recipient names but no phone numbers.
- The separate Admin app retrieves phone details only through `admin_get_order_contact_details(order_id)`.
- Verify that no customer/courier mobile query requests the contact phone columns and no Admin screen directly selects phone columns from `order_contacts`.

## 2. Courier approval gate

Use two courier accounts: one pending review and one approved.

- A pending courier can update their availability preference but receives no rows from the open-order feed.
- An approved, available courier can see pending, unassigned orders.
- An approved but unavailable courier cannot see the open-order feed.
- The assigned courier can still read their own assigned order.
- A pending courier cannot accept an order or advance its delivery status.

## 3. Delivery confirmation and preference

Test with a customer account and its assigned, approved courier.

- A new profile has `delivery_code_enabled = false`.
- With the preference off, a new order snapshots `delivery_code_required = false`; the courier handover completes the order without creating a code.
- Turn the preference on, create a new order, and verify `delivery_code_required = true`.
- Turn the profile preference off after that order is created; the existing order must still require its code.
- For a code-required order, handover changes status to `awaiting_confirmation`, creates a hashed four-digit code, and sends the code only in the customer's notification.
- A wrong code increments attempts and does not complete the order.
- A valid code completes the order and marks the code consumed.
- A sixth attempt is rejected after five failed attempts.
- Expired and already-consumed codes are rejected.
- Directly calling `advance_delivery_status` with `completed` is rejected.
- Existing eight-character legacy hashes remain verifiable during migration.
- With code preference disabled, only the assigned, approved, available courier may use the handover RPC to complete the order.
- A courier cannot call the progress RPC to move directly from `in_transit` to `completed`, irrespective of the preference.

## 4. Client checks

Run in `mobile/`:

- `flutter analyze --no-fatal-infos`
- `flutter test`

Also perform an Android device test for customer and courier flows after the development database migration has been applied.

## Current execution status

- Static source review: completed for the current security migration set.
- Contact-number access: test-branch column-level grants and staff-only RPC are authored; database/JWT role tests are pending.
- Delivery workflow: guarded RPC definitions and the separate assigned-courier eligibility migration are authored on the test branch; database/JWT role tests are pending.
- Staff/courier hardening: migration and static assertions are authored; runtime role matrix is pending. Assigned-order progress now has a separate approved-courier helper that intentionally ignores availability, while feed/assignment eligibility still requires availability.
- Flutter CI run `51987977775`, run #249, for commit `d8ff748b4de63b439ac9268d364a769d00a48a17`: `analyze-and-test` passed (Setup Flutter, dependency install, Dart analysis, Flutter tests, Admin dependency install and Admin analysis).
- Android APK job: skipped because staging URL/key are not configured.
- Supabase migration execution and role-based integration tests: pending a separately approved isolated development database. No Supabase development branch currently exists.
- Android device test: pending.
- Visual design parity review: pending.

## 5. Customer and courier role separation

Use one customer profile, one courier profile, and staff/unknown-role test sessions.

- A customer can enter the customer app.
- A customer with courier access can enter the courier area only when the courier entry is selected.
- A courier can enter the courier app but cannot enter the customer app.
- Staff and unknown roles cannot enter either customer or courier app.
- Calling `create_order(...)` as a courier is rejected by the database, even if the client UI is bypassed.
- Calling `set_delivery_code_preference(...)` as a courier is rejected by the database.
- A customer can create orders and change their delivery-code preference.
- Confirm role matching remains case-insensitive and ignores surrounding whitespace.

## 6. Same-account courier eligibility and migration preflight

- A customer profile with `courier_enabled = true`, `courier_review = approved`, and `is_available = true` is recognized by `is_approved_available_courier()` and may see the open-order feed.
- The same profile with review pending/rejected or unavailable receives no open-order feed.
- A regular customer with `courier_enabled = false` is not treated as an active courier.
- A courier-role profile remains subject to the same approved-and-available checks.

## 6A. Assigned-order progress when courier availability changes

Use an approved courier account and a separate pending/rejected courier account. Prepare an order assigned to the approved courier before changing availability.

- An approved, available courier can see the open-order feed and accept/receive a new assignment.
- An approved courier marked unavailable cannot see open orders and cannot accept or receive a new assignment.
- If an approved courier becomes unavailable after an order is assigned, that same courier can still move the assigned order from `assigned` to `picked_up`, then from `picked_up` to `in_transit`.
- The same approved-but-unavailable assigned courier can request delivery confirmation for their own `in_transit` order.
- If the order requires a code, the same approved-but-unavailable assigned courier can submit the code; success completes the order and consumes the code.
- If the order does not require a code, only the same approved-but-unavailable assigned courier can complete it through the handover RPC.
- A different approved courier cannot advance, request confirmation for, or confirm another courier's assigned order.
- A pending or rejected courier cannot advance, request confirmation for, or confirm an order even if the order's courier_id is manually set to that account in a disposable test fixture.
- Availability remains required for open-order visibility and assignment; this migration must not weaken `is_approved_available_courier()`.
- Confirm the three delivery RPCs still reject direct transition to `completed` through `advance_delivery_status`, preserve the 24-hour expiry, five-attempt limit, consumed-code check, and legacy eight-character hash support.

- Before any database apply, enumerate migration versions and reject duplicate version identifiers.
- Compare repository migration versions with the target database migration history; do not rename or reorder already-deployed migrations without checking the actual database history first.

## Migration preflight finding

The repository currently contains duplicate timestamp/version prefixes among existing migration filenames, including the `20261221150000` and `20261221160000` groups. This is a migration-history blocker that must be reconciled against the target database before running Supabase CLI migration push. No migration was applied as part of this review.

## 7. Production read-only audit snapshot (2026-12-27)

The following were verified with read-only queries against Production; no SQL was applied:

- `authenticated` has table-level SELECT on `public.order_contacts`; consequently it also has SELECT on `sender_phone` and `recipient_phone`. The current RLS policy allows customer, assigned courier, or admin rows, so this is a confirmed phone-privacy exposure at the database permission layer.
- `public.admin_get_order_contact_details(uuid)` does not exist in Production.
- `authenticated` cannot execute `request_delivery_confirmation(uuid)` or `confirm_delivery_code(uuid,text)`.
- `authenticated` can execute `advance_delivery_status(uuid,order_status)`; the currently deployed function permits legacy direct completion paths without a code.
- Production `create_order` does not explicitly require `profiles.role = 'customer'`.
- Production `advance_delivery_status` allows `in_transit -> completed` and maps `awaiting_confirmation` to direct completion for legacy clients.
- The test-branch migration revokes direct contact table access, creates the staff-only contact RPC, grants authenticated execution to the guarded delivery RPCs, and restricts `create_order` to customer profiles. These changes have not been applied to any database.

## 8. Migration history reconciliation — unresolved

Production migration history reports these relevant entries:
- `20261221102346 restrict_direct_order_inserts`
- `20261221110043 align_profile_phone_validation`
- `20261221112222 super_admin_order_history_soft_delete`
- `20261221112306 super_admin_order_history_soft_delete`
- `20261221114824 super_admin_restore_deleted_orders`

The repository's `main` branch has colliding filename versions `20261221150000` and `20261221160000`. The migration-history listing exposes version/name metadata, not the SQL body that was applied. Therefore the matching names are not sufficient proof that the SQL contents are identical. Do not rename, delete, re-stamp, or re-apply these migrations until the exact deployed SQL is recovered from the authoritative repository history or deployment artifacts and compared. The duplicate versions block a safe CLI migration preflight.

## 9. Read-only reconciliation of legacy migration effects (2026-12-26)

Compared the four current `main` migration files with Production catalog state. This is an effects comparison, not proof of the exact historical SQL bytes recorded by Supabase:

| Repository migration | Observed Production effect | Assessment |
|---|---|---|
| `20261221150000_restrict_direct_order_inserts.sql` | `authenticated` has no INSERT grant on `orders` or `order_contacts` in the role-grant listing. | Effect appears present; policy/function history still needs exact audit. |
| `20261221150000_super_admin_order_history_soft_delete.sql` | `orders.deleted_at/deleted_by/deletion_reason` exist; `orders_not_deleted_created_idx` exists; the three named read policies exist; `super_admin_delete_order(uuid,text)` exists and is executable by authenticated but not anon. | Strong schema/function effect match. |
| `20261221160000_align_profile_phone_validation.sql` | `update_my_profile(text,text,text)` and `register_as_courier(text,text,text)` exist; authenticated execute=true, anon=false. | Function/ACL effect match; exact function-body equivalence not yet hashed/compared. |
| `20261221160000_super_admin_restore_deleted_orders.sql` | `super_admin_list_deleted_orders()` and `super_admin_restore_order(uuid)` exist; authenticated execute=true, anon=false. | Function/ACL effect match. |

The Production ledger still reports two rows named `super_admin_order_history_soft_delete`, while the repository has one soft-delete file and a separate restore file. Catalog effects confirm that both delete and restore capabilities exist in Production, but do not prove which ledger row corresponds to which SQL file. Do not repair ledger rows or rename migrations on this evidence alone.

**Additional confirmed blocker:** the Production `contacts_read_customer_assigned_courier_admin` policy still allows customer/assigned-courier/admin rows, while authenticated retains table-level SELECT on `order_contacts` and phone-column SELECT. This remains a confirmed phone privacy exposure until a reviewed database fix is applied.

All checks in this section were read-only. No SQL, migrations, production settings, or main-branch files were changed.

## 10. Added static delivery security assertions

Added `supabase/diagnostics/assert_delivery_security_boundary.sql` on the test branch. It checks:
- Authenticated users cannot directly read contact phone columns; participant names remain readable.
- Anonymous users cannot execute delivery RPCs; authenticated users have the required RPC grants.
- Courier progress RPC does not expose a direct completion path.
- Handover and confirmation functions contain the expected courier, preference, expiry, attempt-limit and consumption checks.
- Order creation and delivery-code preference are customer-only.
- Staff phone lookup checks the four permitted staff roles.

This is a static catalog/source assertion script, not a runtime JWT test. It has not been run because no isolated Supabase development branch has been authorized or created.
