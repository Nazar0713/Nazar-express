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


## Detailed body comparisons completed in this pass

The following comparisons used the SQL text stored in Production's
`supabase_migrations.schema_migrations.statements[1]` and the current
`main` branch files.

| Production version(s) | Main file / related change | Finding |
|---|---|---|
| 20261220055115 | `20261220100000_temporarily_disable_delivery_confirmation_codes.sql` | Strong content match. Both replace `create_order` and `advance_delivery_status` with the temporary no-code path and revoke code confirmation. Formatting and exact text differ; treat as semantically related, not byte-identical. |
| 20261220065402 | `20261220120000_restrict_notification_updates_to_read_flag.sql` | Exact purpose and same two privilege statements. |
| 20261220143530 | `20261221130000_align_courier_visibility_and_notifications.sql` | **Not equivalent.** Production version requires approved + available courier in `is_active_courier` and `is_approved_available_courier`, and gates `set_courier_availability(true)` on approval. Main file intentionally permits registered unapproved couriers to view open orders / toggle availability, while separately gating acceptance. |
| 20261220143724 | No exact same-version main file | Production defines admin courier activation and rejects activation unless courier review is approved. |
| 20261220144008 | Related to `20261221120000_restore_secure_delivery_confirmation.sql` | Production explicitly gates delivery status progression on approved courier and permits only pickup/in-transit/completed path; main secure-confirmation file uses approved courier checks but has a distinct awaiting-confirmation transition. Later Production records modify this flow again. |
| 20261220170401 | No exact same-version main file | Production notification trigger targets only approved, available couriers. Main `20261221130000` trigger targets registered couriers without approval/availability filters; this is a material behavior difference. |
| 20261220170510, 20261220171344, 20261220173053, 20261220173353 | Related delivery-code functions in `20261221120000_restore_secure_delivery_confirmation.sql` | Production history shows a staged sequence: require code for completion, add request RPC, grant confirmation RPC, then change code to 4-digit numeric. The main file is an earlier 8-character alphanumeric implementation, not a final-state replacement. |
| 20261221101420 | `20261221140000_harden_customer_order_creation.sql` | Strong content match: validated profile, staff exclusion, field bounds, and order/contact insertion. Production version also creates an 8-character code; later Production migrations replace this with a 4-digit flow and then temporary no-code compatibility. |
| 20261221102346 | `20261221150000_restrict_direct_order_inserts.sql` | Exact purpose and same revoke/drop-policy operations. |
| 20261221110043 | `20261221160000_align_profile_phone_validation.sql` | Strong content match for profile and courier registration validation. |
| 20261221112222 and 20261221112306 | `20261221150000_super_admin_order_history_soft_delete.sql` | Production registry contains **two** records with the same migration name and substantially the same soft-delete SQL. Main has one file with a different version prefix. This requires history reconciliation; do not replay either record. |
| 20261221114824 | `20261221160000_super_admin_restore_deleted_orders.sql` | Strong content match for list/restore RPCs and grants. |
| 20261225143650 and 20261225143838 | Four-digit delivery-code behavior | Production has separate, later migrations for 4-digit generation and validation. Main's 8-character confirmation migration is not equivalent to this final behavior. |
| 20261225144202 and 20261225144233 | Temporary no-code compatibility | Production deliberately disables code RPCs and lets approved couriers complete orders without a code; the later compatibility migration maps legacy `awaiting_confirmation` requests to `completed`. This matches the currently observed Production legacy path. |

### Security / product implications

1. **Courier visibility is a deliberate policy difference to review.** Production's recorded migration `20261220143530` is stricter than the current main migration `20261221130000`. The current main migration comments explicitly say unapproved registered couriers can view open orders; Production's historical `is_active_courier` implementation required approval. Do not silently choose one policy. Confirm intended product behavior and compare current live function definitions before rollout.
2. **Courier notifications also differ.** Production migration `20261220170401` filters to approved and available couriers. Main's `20261221130000` sends notifications to all registered couriers. This can create extra notifications to pending/unavailable couriers; it is not by itself proof they can accept orders.
3. **Delivery-code history is intentionally non-linear.** Production has 8-character, then 4-digit, then temporary no-code compatibility stages. The live code flow and Flutter RPCs must be reconciled against the final live functions, not against one earlier migration file.
4. **Soft-delete appears twice in Production history.** The two records have the same name and substantially duplicated SQL. Preserve both registry records during audit; do not attempt to delete or mark them again.

These findings are based on recorded migration SQL and repository file content.
They are not a full live-schema diff and do not establish that every historical
function definition is still active today.


## Current live Production runtime checks (read-only)

A separate read-only query inspected the current definitions and EXECUTE privileges
of the delivery/courier functions. This is a runtime snapshot, distinct from
the historical migration registry.

| Function | Current live behavior / access |
|---|---|
| `accept_order(uuid)` | SECURITY DEFINER; authenticated EXECUTE granted; calls `is_approved_available_courier()` before assigning a pending unassigned order. |
| `is_approved_available_courier()` | Requires courier role/enabled, review = approved, and is_available = true. |
| `is_active_courier()` | Requires courier role/enabled and is_available = true, but does **not** check review status. This allows pending couriers to pass this helper when the RLS open-order predicate uses it. |
| `set_courier_availability(boolean)` | Allows a registered courier to toggle availability without checking approval. Authenticated EXECUTE granted. |
| `notify_active_couriers_new_order()` | Current trigger function targets all registered couriers (courier role or courier_enabled), without approval or availability filter. |
| `advance_delivery_status(uuid, order_status)` | Requires approved courier and assigned-courier ownership. Current compatibility behavior maps `awaiting_confirmation` to `completed` and also permits direct completion from `in_transit`; no code required on this path. |
| `request_delivery_confirmation(uuid)` | Function exists and generates a 4-digit numeric code, but authenticated EXECUTE is **not** granted. |
| `confirm_delivery_code(uuid,text)` | Function exists, validates 4 numeric digits, expires after 24 hours, and caps attempts at five; authenticated EXECUTE is **not** granted. |
| `complete_delivery_without_code(uuid)` | Not found. |
| `get_order_contacts(uuid[])` | Not found in Production at time of check. |

### Flutter-to-Production implications

The current `main` branch Flutter source calls `confirm_delivery_code`, but does
not call `request_delivery_confirmation` or `complete_delivery_without_code`.
Because `confirm_delivery_code` has no authenticated EXECUTE grant, that
client RPC call will be rejected by PostgreSQL permissions. The app's
`advance_delivery_status` RPC is available and the live function still permits
the legacy no-code completion path, so the app may still complete an order
without code through its status transition flow.

The current `main` branch Flutter source also calls `set_courier_availability`
and `accept_order`; both have authenticated EXECUTE. The live DB keeps
approval enforcement in `accept_order`, not in the availability toggle or
open-order visibility helper. This is consistent with the current main
migration's stated UX policy, although it differs from earlier Production
registry versions.

### Corrected interpretation

Historical registry rows `20261220143530` and `20261220170401` are not the
current definitions of the related functions. Later applied SQL or manual
changes have replaced those definitions. The current runtime snapshot matches
the permissive open-order visibility / notification behavior in main's
`20261221130000_align_courier_visibility_and_notifications.sql`, while
preserving approved-courier checks for acceptance and delivery progress.

No privileges or function definitions were changed during this inspection.
