# Production migration registry vs main branch inventory

Date: 2026-12-31

## Read-only inventory

Compared the live Production `supabase_migrations.schema_migrations` registry
with the GitHub `main` branch `supabase/migrations/` directory.

- Production registry records: **58**
- Main-branch migration SQL files: **43**
- Exact version-prefix matches: **31**
- Production registry versions without an exact same-prefix file on main: **27**

The 27 version IDs without an exact same-prefix file are:

| Production version | Recorded name |
|---|---|
| 20261220055115 | temporarily_disable_delivery_confirmation_codes |
| 20261220065402 | restrict_notification_updates_to_read_flag |
| 20261220143530 | require_approved_courier_for_order_actions |
| 20261220143724 | require_approved_courier_for_admin_activation |
| 20261220144008 | require_approved_courier_for_delivery_progress |
| 20261220170401 | notify_only_approved_available_couriers |
| 20261220170510 | require_delivery_code_for_completion |
| 20261220171344 | add_delivery_confirmation_code_request |
| 20261220173053 | grant_customer_delivery_confirmation_rpc |
| 20261220173353 | change_delivery_code_to_four_digits |
| 20261221101420 | harden_customer_order_creation |
| 20261221102346 | restrict_direct_order_inserts |
| 20261221110043 | align_profile_phone_validation |
| 20261221112222 | super_admin_order_history_soft_delete |
| 20261221112306 | super_admin_order_history_soft_delete |
| 20261221114824 | super_admin_restore_deleted_orders |
| 20261222193741 | create_nazar_express_ai_team |
| 20261225143650 | restore_four_digit_delivery_code |
| 20261225143838 | align_four_digit_confirmation_validation |
| 20261225144202 | temporarily_disable_courier_confirmation_codes |
| 20261225144233 | support_legacy_app_no_code_delivery_completion |
| 20261225172152 | 20261225180000_telegram_account_linking |
| 20261225172157 | 20261225210000_telegram_webhook_idempotency |
| 20261225172203 | 20261226090000_telegram_logistics_bot |
| 20261225172208 | 20261226100000_telegram_message_outbox |
| 20261225190231 | telegram_webhook_retry_recovery_and_trigger_permissions |
| 20261225190311 | preserve_customer_role_for_telegram_couriers |

## What this proves — and does not prove

This is an exact filename-prefix comparison only. A missing version prefix does
**not** prove that the migration's effect is missing from Production. The
change may have been recorded under a different version, consolidated,
renamed, or manually executed. Conversely, a same-prefix file does not prove
that its current contents are byte-identical to the SQL recorded in
Production.

Seven of the listed records (AI team and six Telegram-related migrations)
have exact SQL archived in `supabase/recovered_migrations/` from the
Production migration registry. The other records still require a
migration-by-migration source/body comparison. Do not label them recovered
or equivalent until verified.

The main branch contains migration
`20261227170000_restrict_order_contact_phone_access.sql`, but the live
Production check found that `public.get_order_contacts(uuid[])` is absent.
That migration is therefore not confirmed as applied in Production. The
Flutter contact-RPC change is kept in Draft PR #52 pending isolated staging
validation.

## Safety status

- Read-only inspection only; no database was changed.
- No migration was applied to Production or the blank test project.
- Do not replay, rename, delete, mark as applied, or merge migrations based
  only on version differences.
- The blank test project must not be used as if it were a restored baseline.
  First reconstruct and validate a schema-only baseline with verified
  provenance, then test candidate migrations there.
