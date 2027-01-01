# Production migration recovery archive

This directory contains exact SQL statements recovered from the Production project's
`supabase_migrations.schema_migrations.statements[1]` records.

## Reconciliation status

- Production migration-history records inspected: **58**.
- Exact version-prefix files already present in the test branch's `supabase/migrations/`: **31**.
- Production records without an exact version-prefix file in that branch: **27**; all 27 have been archived here.
- The archive includes the original Production version and recorded name in each filename and header.
- Two Production records share the name `super_admin_order_history_soft_delete` but have different versions; both are preserved separately.

This is a provenance archive, not a runnable migration directory. Some archived SQL may be functionally represented by differently timestamped or revised files in the test branch. A version/name match or similar filename is not proof of safe equivalence. In particular, do not copy these files into `supabase/migrations/`, run them against the test project, or apply them to Production until dependency order, duplicate effects, current schema, and exact SQL equivalence have been reviewed.

## Archived files

- `20261220055115_temporarily_disable_delivery_confirmation_codes.sql`
- `20261220065402_restrict_notification_updates_to_read_flag.sql`
- `20261220143530_require_approved_courier_for_order_actions.sql`
- `20261220143724_require_approved_courier_for_admin_activation.sql`
- `20261220144008_require_approved_courier_for_delivery_progress.sql`
- `20261220170401_notify_only_approved_available_couriers.sql`
- `20261220170510_require_delivery_code_for_completion.sql`
- `20261220171344_add_delivery_confirmation_code_request.sql`
- `20261220173053_grant_customer_delivery_confirmation_rpc.sql`
- `20261220173353_change_delivery_code_to_four_digits.sql`
- `20261221101420_harden_customer_order_creation.sql`
- `20261221102346_restrict_direct_order_inserts.sql`
- `20261221110043_align_profile_phone_validation.sql`
- `20261221112222_super_admin_order_history_soft_delete.sql`
- `20261221112306_super_admin_order_history_soft_delete.sql`
- `20261221114824_super_admin_restore_deleted_orders.sql`
- `20261222193741_create_nazar_express_ai_team.sql`
- `20261225143650_restore_four_digit_delivery_code.sql`
- `20261225143838_align_four_digit_confirmation_validation.sql`
- `20261225144202_temporarily_disable_courier_confirmation_codes.sql`
- `20261225144233_support_legacy_app_no_code_delivery_completion.sql`
- `20261225172152_20261225180000_telegram_account_linking.sql`
- `20261225172157_20261225210000_telegram_webhook_idempotency.sql`
- `20261225172203_20261226090000_telegram_logistics_bot.sql`
- `20261225172208_20261226100000_telegram_message_outbox.sql`
- `20261225190231_telegram_webhook_retry_recovery_and_trigger_permissions.sql`
- `20261225190311_preserve_customer_role_for_telegram_couriers.sql`

## Safety

- No SQL from this archive has been applied to the test or Production project.
- Production schema was queried read-only during recovery.
- Do not mark migrations as applied manually.
- Do not run the entire archive as a batch.
- The current test branch also contains newer migration files that do not correspond to a Production migration-history record; those require separate review.


## Current registry update — 2027-01-01

The counts above describe the original 2026-12-31 recovery snapshot. A subsequent read-only check of the current Production registry returned 62 records. Four additional SQL statements were recovered from `supabase_migrations.schema_migrations.statements[1]` and archived:

- `20270101103252_only_approved_couriers_see_open_orders.sql`
- `20270101103302_priced_orders.sql`
- `20270101103939_telegram_bot_order_actions.sql`
- `20270101112549_telegram_load_board.sql`

The archive now contains 31 SQL files corresponding to the 31 current Production history rows that do not have an exact version-prefix file in `test/security-pr18-phone-privacy/supabase/migrations/`. The current active branch contains 31 exact version-prefix matches. See `CURRENT_RECONCILIATION_2027-01-01.md` for the current 62-record count and the four new recovery details.

This update is archival only. It does not change the active migration directory or either database.
