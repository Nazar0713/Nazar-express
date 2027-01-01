# Nazar Express migration-history reconciliation snapshot

Date: 2027-01-01
Method: read-only comparison of the Supabase project's migration history against SQL filenames in GitHub branch `test/security-pr18-phone-privacy`.
No migrations were applied, edited, renamed, deleted, or marked as applied.

## Counts

- Supabase project migration-history entries: **62**
- SQL migration files in the GitHub test branch: **45**
- Exact 14-digit version-prefix matches: **31**
- Database history entries without an exact filename-prefix match: **31**

An unmatched version does not prove that SQL is missing. Migrations may have been renamed, consolidated, re-versioned, or removed from the current branch after application. This snapshot is a reconciliation queue, not a deployment instruction.

## Unmatched database history entries

| Version | Recorded migration name |
|---|---|
| `20261220055115` | `temporarily_disable_delivery_confirmation_codes` |
| `20261220065402` | `restrict_notification_updates_to_read_flag` |
| `20261220143530` | `require_approved_courier_for_order_actions` |
| `20261220143724` | `require_approved_courier_for_admin_activation` |
| `20261220144008` | `require_approved_courier_for_delivery_progress` |
| `20261220170401` | `notify_only_approved_available_couriers` |
| `20261220170510` | `require_delivery_code_for_completion` |
| `20261220171344` | `add_delivery_confirmation_code_request` |
| `20261220173053` | `grant_customer_delivery_confirmation_rpc` |
| `20261220173353` | `change_delivery_code_to_four_digits` |
| `20261221101420` | `harden_customer_order_creation` |
| `20261221102346` | `restrict_direct_order_inserts` |
| `20261221110043` | `align_profile_phone_validation` |
| `20261221112222` | `super_admin_order_history_soft_delete` |
| `20261221112306` | `super_admin_order_history_soft_delete` |
| `20261221114824` | `super_admin_restore_deleted_orders` |
| `20261222193741` | `create_nazar_express_ai_team` |
| `20261225143650` | `restore_four_digit_delivery_code` |
| `20261225143838` | `align_four_digit_confirmation_validation` |
| `20261225144202` | `temporarily_disable_courier_confirmation_codes` |
| `20261225144233` | `support_legacy_app_no_code_delivery_completion` |
| `20261225172152` | `20261225180000_telegram_account_linking` |
| `20261225172157` | `20261225210000_telegram_webhook_idempotency` |
| `20261225172203` | `20261226090000_telegram_logistics_bot` |
| `20261225172208` | `20261226100000_telegram_message_outbox` |
| `20261225190231` | `telegram_webhook_retry_recovery_and_trigger_permissions` |
| `20261225190311` | `preserve_customer_role_for_telegram_couriers` |
| `20270101103252` | `only_approved_couriers_see_open_orders` |
| `20270101103302` | `priced_orders` |
| `20270101103939` | `telegram_bot_order_actions` |
| `20270101112549` | `telegram_load_board` |

## Review cautions

- Two distinct recorded versions share the name `super_admin_order_history_soft_delete`; preserve both records and investigate their original SQL independently.
- Several recorded Telegram migrations use a version prefix different from the date-like timestamp embedded in the current repository filename. Do not treat name similarity as proof of equivalence.
- The current branch contains files with similar names for some entries, but no one-to-one mapping is approved by this snapshot.
- The security-test Supabase project is separate and currently has no public application tables or delivery RPCs. It is not yet a restored integration-test copy of the application.

## Required next steps

1. Recover original migration SQL from Git history, deployment records, or a trusted backup.
2. Build a reviewed mapping from each database version to its exact SQL content and source commit.
3. Identify duplicate, consolidated, and re-versioned migrations and document why each is equivalent.
4. Reconstruct the application schema only in the isolated security-test project using an approved sequence and synthetic data.
5. Verify the reconstructed schema and RPCs before any future release decision.

**Do not run historical migrations against the live Nazar Express project to reconcile the mismatch. Do not modify its migration history. Do not merge PR #33 or apply its migrations to Production.**
