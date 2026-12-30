# Branch / Production migration version comparison

Date: 2026-12-31

## Inventory

Read-only comparison of the Production migration registry and the branch
`test/security-pr18-phone-privacy`:

- Production registry: 58 migration records.
- Active branch `supabase/migrations`: 44 SQL files.
- 31 Production version IDs have a same-prefix active migration file.
- The remaining 27 Production version IDs have corresponding SQL files in
  `supabase/recovered_migrations/` (the archived filenames use the Production
  version IDs).

## Active-branch files without an exact Production version ID

The following 13 active-branch files do not have a matching version ID in the
current Production migration registry:

| File |
|---|
| `20261220100000_temporarily_disable_delivery_confirmation_codes.sql` |
| `20261220120000_restrict_notification_updates_to_read_flag.sql` |
| `20261221120000_restore_secure_delivery_confirmation.sql` |
| `20261221130000_align_courier_visibility_and_notifications.sql` |
| `20261221140000_harden_customer_order_creation.sql` |
| `20261221150000_restrict_direct_order_inserts.sql` |
| `20261221150000_super_admin_order_history_soft_delete.sql` |
| `20261221160000_align_profile_phone_validation.sql` |
| `20261221160000_super_admin_restore_deleted_orders.sql` |
| `20261225144500_hide_order_contact_phones_from_participants.sql` |
| `20261226120000_require_delivery_code_for_completion.sql` |
| `20261226130000_customer_delivery_code_preference.sql` |
| `20261230190000_require_approved_courier_assignment.sql` |

## Interpretation limits

A missing exact version ID does **not** prove that the SQL change is absent
from Production. Some changes may have been manually executed, consolidated,
renamed, or recorded under a different version. The list is a version-ID
comparison only. Each file must be compared with the actual Production
definitions and archived migration SQL before any bootstrap or deployment.

In particular, do not replay these files just because their version IDs are
not present. Some may overlap with changes already present in Production,
and some may change live order state or permissions.

## Safety

This document is inventory only. No database was changed. Do not apply,
rename, delete, mark as applied, or merge migrations based only on this list.
