# Delivery-code preference runtime gap — 2027-01-01

## Executive finding

The customer-controlled delivery-code preference is **not deployed in the current Production database**.

Read-only checks against Production project `gngzbkqmgmouelsvtjqo` found:

- `public.profiles.requires_delivery_code`: absent.
- `public.orders.requires_delivery_code`: absent.
- `public.complete_delivery_without_code(uuid)`: absent.
- The Production migration registry contains the older four-digit-code migrations, but does not contain `20261226130000_customer_delivery_code_preference`.

Therefore the live Production `request_delivery_confirmation` and `confirm_delivery_code` functions cannot enforce the customer preference column. This is not merely a missing conditional in an otherwise deployed feature: the preference feature itself is not deployed.

## PR branch implementation

The PR branch contains `20261226130000_customer_delivery_code_preference.sql`, which:
- adds the preference columns to profiles and orders;
- snapshots the customer's preference into new orders;
- checks the preference in `request_delivery_confirmation` and `confirm_delivery_code`;
- adds `complete_delivery_without_code(uuid)` for the assigned approved courier when the order is in transit and the customer opted out.

The later `20270101170000_operator_cancellation_and_numeric_delivery_codes.sql` depends on that migration. It now:
1. has an explicit preflight check for both preference columns;
2. redefines both delivery-code RPCs using the preference-aware definitions from the earlier migration, instead of only checking for four-digit syntax;
3. keeps the four-digit numeric code and order-cancellation changes.

This ensures the later migration fails with a clear dependency message if it is run without the customer-preference migration.

## Security note: SHA-256 versus HMAC

The four-digit code is still stored as an ordinary SHA-256 digest in the current migration design. A four-digit code has only 10,000 possible values; a database dump can be attacked offline by trying all possible values. The existing five-attempt limit protects the online RPC path, but it does not prevent offline guessing after a database compromise.

The separate HMAC design document proposes a dedicated high-entropy secret stored in Supabase Vault. HMAC is **not yet implemented**. It must be added as a separate, carefully tested migration after the isolated test database has the required application schema and Vault secret. Never put the secret in the repository or mobile app.

## Safe next steps

1. Replay the active migration sequence in the isolated Security Test project, not Production.
2. Confirm the customer preference columns and no-code completion RPC exist there.
3. Test both preference states end-to-end: enabled requires a code; disabled permits only the assigned approved courier to complete from `in_transit`.
4. Test numeric code validation, expiry, five failed attempts, duplicate requests and order status transitions.
5. Implement and test HMAC using a test-only Vault secret.
6. Only after these tests, review whether the migration sequence can be reconciled with Production history.

## Safety boundary

All Production checks above were SELECT-only. No Production or Security Test schema/data was modified. PR #33 remains Draft and unmerged. Do not apply these migrations to Production without an approved backup and explicit release authorization.
