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

## 4. Client checks

Run in `mobile/`:

- `flutter analyze --no-fatal-infos`
- `flutter test`

Also perform an Android device test for customer and courier flows after the development database migration has been applied.

## Current execution status

- Static source review: completed.
- Staff phone access: added through a role-checked RPC; staging role tests pending.
- Flutter CI for commit `7f1abf6bcf9bfef7bf4c0b6d2bed7b56d2bad507`: passed; rerun required after subsequent Admin RPC integration.
- Supabase migration execution and role-based integration tests: pending a separately approved development branch.
- Android device test: pending.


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
- Before any database apply, enumerate migration versions and reject duplicate version identifiers.
- Compare repository migration versions with the target database migration history; do not rename or reorder already-deployed migrations without checking the actual database history first.

## Migration preflight finding

The repository currently contains duplicate timestamp/version prefixes among existing migration filenames, including the `20261221150000` and `20261221160000` groups. This is a migration-history blocker that must be reconciled against the target database before running Supabase CLI migration push. No migration was applied as part of this review.
