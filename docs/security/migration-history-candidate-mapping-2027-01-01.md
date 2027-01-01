# Migration-history candidate mapping (read-only review)

Date: 2027-01-01  
Repository: `Nazar0713/Nazar-express`  
Branch reviewed: `test/security-pr18-phone-privacy`  
Database snapshot: Supabase migration-history snapshot recorded in `migration-history-reconciliation-2027-01-01.md`.

## Scope and evidence standard

This is a candidate index, **not an approved equivalence map**. The GitHub branch contains 45 migration files while the Supabase history snapshot contains 62 entries. The database history provides version and name metadata, but the original SQL bodies for the unmatched database versions have not yet been recovered. Therefore matching a similar filename or function name is not proof that two migrations have identical effects.

No database was changed. No migration was applied, reverted, renamed, or marked as applied. Production remains untouched.

## Candidate mappings found by repository inspection

| Database history version and name | Current branch candidate | Evidence currently available | Status |
|---|---|---|---|
| `20261220055115 temporarily_disable_delivery_confirmation_codes` | `20261220100000_temporarily_disable_delivery_confirmation_codes.sql` | Exact name match; candidate file replaces `create_order` and `advance_delivery_status`. Original DB SQL body unavailable. | Name-only candidate |
| `20261220065402 restrict_notification_updates_to_read_flag` | `20261220120000_restrict_notification_updates_to_read_flag.sql` | Exact name match; candidate is a small policy/permission migration. Original DB SQL body unavailable. | Name-only candidate |
| `20261220170510 require_delivery_code_for_completion` | `20261226120000_require_delivery_code_for_completion.sql` | Exact name match; candidate defines delivery-confirmation RPCs and status progression. Original DB SQL body unavailable. | Name-only candidate |
| `20261221101420 harden_customer_order_creation` | `20261221140000_harden_customer_order_creation.sql` | Exact name match; candidate replaces `public.create_order`. | Name-only candidate |
| `20261221102346 restrict_direct_order_inserts` | `20261221150000_restrict_direct_order_inserts.sql` | Exact name match; candidate is a small SQL policy/permission migration. | Name-only candidate |
| `20261221110043 align_profile_phone_validation` | `20261221160000_align_profile_phone_validation.sql` | Exact name match; candidate filename exists. | Name-only candidate |
| `20261221112222 super_admin_order_history_soft_delete` | `20261221150000_super_admin_order_history_soft_delete.sql` | Exact name match; candidate defines `super_admin_delete_order` and related policies. There are two DB history rows with this name. | Ambiguous; do not map both |
| `20261221112306 super_admin_order_history_soft_delete` | No second exact-name candidate in current directory | Same name as the prior DB row; only one current candidate file found. | Unresolved duplicate |
| `20261221114824 super_admin_restore_deleted_orders` | `20261221160000_super_admin_restore_deleted_orders.sql` | Exact name match; candidate defines list/restore RPCs. | Name-only candidate |
| `20261220143530 require_approved_courier_for_order_actions` | `20261230190000_require_approved_courier_assignment.sql` | Similar topic; candidate replaces `admin_manage_order`. Name and timestamp differ. | Weak semantic candidate |
| `20261220143724 require_approved_courier_for_admin_activation` | No verified candidate | The current branch contains admin/courier permission migrations, but none has been proven equivalent to this entry. | Unresolved |
| `20261220144008 require_approved_courier_for_delivery_progress` | No verified candidate | The current branch contains delivery progression logic in other files, but no original SQL comparison is available. | Unresolved |
| `20261220170401 notify_only_approved_available_couriers` | `20261221130000_align_courier_visibility_and_notifications.sql` | Candidate includes active-courier notification and availability logic. This may overlap more than one historical migration. | Weak semantic candidate |
| `20261220171344 add_delivery_confirmation_code_request` | `20261221120000_restore_secure_delivery_confirmation.sql` or `20261226120000_require_delivery_code_for_completion.sql` | Both current files relate to delivery confirmation; exact original SQL is unavailable. | Unresolved; multiple candidates |
| `20261220173053 grant_customer_delivery_confirmation_rpc` | No verified candidate | Grant statements exist in later confirmation migrations, but no direct mapping evidence. | Unresolved |
| `20261220173353 change_delivery_code_to_four_digits` | `20261226120000_require_delivery_code_for_completion.sql` or `20261226130000_customer_delivery_code_preference.sql` | Current files enforce four-digit confirmation behavior, but the original migration body is unavailable. | Unresolved; possible consolidation |
| `20261222193741 create_nazar_express_ai_team` | No candidate in the current 45-file migration directory | No matching current migration filename was found. | Unresolved |
| `20261225143650 restore_four_digit_delivery_code` | `20261226120000_require_delivery_code_for_completion.sql` | Current candidate contains delivery-code request/confirmation RPCs; historical body unavailable. | Weak semantic candidate |
| `20261225143838 align_four_digit_confirmation_validation` | `20261226120000_require_delivery_code_for_completion.sql` | Current candidate contains confirmation validation; historical body unavailable. | Weak semantic candidate |
| `20261225144202 temporarily_disable_courier_confirmation_codes` | No verified candidate | A prior disable migration exists, but it is not evidence for this later entry. | Unresolved |
| `20261225144233 support_legacy_app_no_code_delivery_completion` | `20261226130000_customer_delivery_code_preference.sql` | Candidate defines `complete_delivery_without_code`; semantic overlap is plausible, not proven. | Weak semantic candidate |
| Telegram entries (`20261225172152`, `20261225172157`, `20261225172203`, `20261225172208`, `20261225190231`, `20261225190311`, `20270101103939`, `20270101112549`) | No current Telegram migration files in the 45-file directory | Existing audit noted timestamp/name differences. The current directory listing does not contain Telegram migration files. | Unresolved; recover original SQL/source commits |
| `20270101103252 only_approved_couriers_see_open_orders` | `20261221130000_align_courier_visibility_and_notifications.sql` | Candidate includes `is_active_courier` and `accept_order`; not proven equivalent. | Weak semantic candidate |
| `20270101103302 priced_orders` | No verified candidate | No matching current migration file was found. | Unresolved |

## What is established

1. The current branch directory contains exactly 45 SQL migration files.
2. Several unmatched database entries have exact *name* matches at different timestamps in the repository. This supports candidate investigation only.
3. Two database history rows share the name `super_admin_order_history_soft_delete`, but only one current same-name SQL file exists. Do not assign the same file to both without recovering their original SQL or deployment evidence.
4. Delivery-confirmation behavior appears across multiple current migrations. Treating these as one-to-one mappings without original SQL would be unsafe.
5. The current migration folder does not contain the Telegram migration files named in the database snapshot.

## Required evidence to approve a mapping

For each unmatched database history row, obtain at least one of:
- the exact original SQL body from a trusted deployment artifact or backup;
- a Git blob/commit containing the original SQL body, with provenance;
- an authoritative deployment record that links the DB version to a specific repository blob and confirms the deployed content hash.

Then compare normalized SQL and dependencies, including function signatures, policies, grants, triggers, constraints, and ordering. A matching filename, function name, or approximate timestamp is insufficient.

## Safety gate

- Keep PR #33 Draft and unmerged.
- Do not apply any migration to the Production Supabase project.
- Do not edit historical migration files or migration-history rows to make the counts match.
- Do not restore an application schema into the isolated security-test project until the migration sequence and source SQL are reviewed.


## Additional Git-history check

A read-only GitHub commit-history query was made for these exact expected paths:
- `supabase/migrations/20261225180000_telegram_account_linking.sql`
- `supabase/migrations/20261225210000_telegram_webhook_idempotency.sql`
- `supabase/migrations/20261226090000_telegram_logistics_bot.sql`
- `supabase/migrations/20261226100000_telegram_message_outbox.sql`
- `supabase/migrations/20261222193741_create_nazar_express_ai_team.sql`
- `supabase/migrations/20270101103939_telegram_bot_order_actions.sql`
- `supabase/migrations/20270101112549_telegram_load_board.sql`

GitHub returned zero commits for each exact path. This establishes only that these exact paths were not found in the repository path-history query; it does not rule out alternate filenames, generated deployment artifacts, another repository, or SQL stored outside GitHub. The Telegram and AI-team DB entries therefore remain unresolved.


## Follow-up: alternate branch recovery evidence

The earlier exact-path commit-history query returned zero commits for the Telegram file paths because those files are absent from the current branch and default-branch path history. A later branch search located the following alternate branches:
- `feature/telegram-logistics-bot` (51 migration files)
- `feature/telegram-only-logistics-v1` (55 migration files)
- `feature/phase6-notifications-telegram` (45 migration files)
- `test/telegram-webhook-retry-recovery` (42 migration files)
- `recovery/production-migration-archive` (44 migration files)

This corrects the earlier broad interpretation: zero commits on the queried path is **not** evidence that the files do not exist anywhere in the repository.

### Newly recovered branch candidates

The branch `feature/telegram-only-logistics-v1` contains these exact migration files:

| Database history entry | Candidate file | Candidate blob SHA | Assessment |
|---|---|---|---|
| `20261225143650 restore_four_digit_delivery_code` | `20261225143650_restore_four_digit_delivery_code.sql` | `1d4be0d533d5723f89b36c06506bfe349fa49385` | Exact version/name candidate |
| `20261225143838 align_four_digit_confirmation_validation` | `20261225143838_align_four_digit_confirmation_validation.sql` | `708d010d0277ecb4483710b8a98bfd91bb0aa472` | Exact version/name candidate |
| `20261225144202 temporarily_disable_courier_confirmation_codes` | `20261225144202_temporarily_disable_courier_confirmation_codes.sql` | Not yet fetched | Exact version/name candidate |
| `20261225144233 support_legacy_app_no_code_delivery_completion` | `20261225144233_support_legacy_app_no_code_delivery_completion.sql` | `d36c16b8a9d5aa3851af1af7013d414862996979` | Exact version/name candidate |
| `20261225172152 20261225180000_telegram_account_linking` | `20261225180000_telegram_account_linking.sql` | `b395cc19e7417be38039b113705bacf5e78b801c` | Same embedded migration filename, but DB version differs |
| `20261225172157 20261225210000_telegram_webhook_idempotency` | `20261225210000_telegram_webhook_idempotency.sql` | `b4fa87218333d66328f87810f9372f74170bf858` | Same embedded migration filename, but DB version differs |
| `20261225172203 20261226090000_telegram_logistics_bot` | `20261226090000_telegram_logistics_bot.sql` | `97e8af4bfb61621013ad756969e613a961096fc3` | Same embedded migration filename, but DB version differs |
| `20261225172208 20261226100000_telegram_message_outbox` | `20261226100000_telegram_message_outbox.sql` | `1345ba0ef3b1e3e8cedc0bd592028ea320b28aa0` | Same embedded migration filename, but DB version differs |

The same branch also contains:
- `20261226120000_telegram_webhook_retry_recovery.sql`
- `20261226130000_preserve_customer_role_for_telegram_couriers.sql`
- `20261226140000_require_approved_courier_for_availability.sql`
- `20261225190000_require_approved_courier_for_availability.sql`

These are plausible candidates for the later Telegram retry, Telegram courier-role, and approved-courier history entries, but the recorded DB versions differ. The exact deployed SQL bodies and provenance still need verification.

### Still unresolved

- `20261222193741 create_nazar_express_ai_team`: no matching migration filename was found in the `ai/agent-team-architecture` branch migration directory (43 files) or the Telegram feature branch directory.
- `20270101103302 priced_orders`: no matching migration filename was found in the branches inspected.
- Several approved-courier history rows do not have exact name matches; similar availability or order-action files are not treated as equivalent.
- The duplicate `super_admin_order_history_soft_delete` history rows remain unresolved. The alternate branch has one same-name file; the migration replay branch has a differently versioned `20261221150002_super_admin_order_history_soft_delete.sql`. This is not enough to map both DB rows.

### Provenance limitation

The blob SHAs above identify exact GitHub file contents on the named feature branch. They do **not** prove those exact blobs were applied to the Supabase project. To approve a mapping, compare them against original deployed SQL, deployment logs, or a trusted backup. Do not edit migration history based only on these candidates.


### Additional exact-file verification

The following additional file was fetched from `feature/telegram-only-logistics-v1` and its Git blob SHA recorded:

| Database history entry | Candidate file | Candidate blob SHA | Notes |
|---|---|---|---|
| `20261225144202 temporarily_disable_courier_confirmation_codes` | `20261225144202_temporarily_disable_courier_confirmation_codes.sql` | `9f77cf904cf4c1bc17c44112562b514e5612fd27` | Candidate temporarily revokes execution on delivery-code RPCs and replaces courier completion flow. |

The branch also contains exact-prefix files for the two four-digit code entries and the legacy no-code completion entry listed above. These filenames strongly improve the candidate mapping, but deployed SQL equivalence still requires source/deployment provenance.

### Pricing and AI branch follow-up

- `feature/phase5-pricing-service-areas` contains 42 migration files, including `20261225151000_route_based_tariffs_and_service_area_seed.sql`. It does not contain a migration named `priced_orders`. The tariff migration is not assumed equivalent to the database's `20270101103302 priced_orders` entry.
- `ai/agent-team-architecture` contains 43 migration files, but no migration named `create_nazar_express_ai_team`. The database entry remains unresolved.


## Follow-up: commit-level provenance for selected candidate files

The branch-specific Git commit history was inspected for the exact migration paths. This provides stronger provenance than filename matching, but it still does not expose a checksum of the SQL body stored by Supabase's migration runner.

### Four-digit delivery-code migrations

| DB history row | Candidate file | Relevant Git commit | Commit message/date (UTC) | Assessment |
|---|---|---|---|---|
| `20261225143650 restore_four_digit_delivery_code` | `20261225143650_restore_four_digit_delivery_code.sql` | `c7ad984b2362` | “fix: align four-digit delivery code migration with applied database version” — 2026-12-25 14:37:00 | Strong corroborating evidence: commit explicitly says aligned with applied DB version. |
| `20261225143838 align_four_digit_confirmation_validation` | `20261225143838_align_four_digit_confirmation_validation.sql` | `461320cfce2a` | “fix: align confirmation validation migration with applied database version” — 2026-12-25 14:38:49 | Strong corroborating evidence: commit explicitly says aligned with applied DB version. |
| `20261225144202 temporarily_disable_courier_confirmation_codes` | `20261225144202_temporarily_disable_courier_confirmation_codes.sql` | `df84261d07aa` | “chore: align migration filename with applied Supabase version” — 2026-12-25 14:42:57 | Strong filename/version provenance; deployed body still needs confirmation. |
| `20261225144233 support_legacy_app_no_code_delivery_completion` | `20261225144233_support_legacy_app_no_code_delivery_completion.sql` | `5e7dec1fac95` | “chore: align migration filename with applied Supabase version” — 2026-12-25 14:43:01 | Strong filename/version provenance; deployed body still needs confirmation. |

### Telegram migration commit sequence

The exact candidate files have the following commit history on `feature/telegram-only-logistics-v1`:

| DB history row | Candidate file | Initial / relevant commits |
|---|---|---|
| `20261225172152 20261225180000_telegram_account_linking` | `20261225180000_telegram_account_linking.sql` | `902e0a81fd2d` (2026-12-25 16:15:09Z), then `ca6237495f56` (2026-12-25 16:26:15Z), which hardens group-chat and concurrent-claim behavior |
| `20261225172157 20261225210000_telegram_webhook_idempotency` | `20261225210000_telegram_webhook_idempotency.sql` | `3b668f1b26d9` (2026-12-25 16:56:46Z), message: add webhook update idempotency |
| `20261225172203 20261226090000_telegram_logistics_bot` | `20261226090000_telegram_logistics_bot.sql` | `beb64e598dda` (17:05:03Z), then role validation `5aea02dd7bfc` (17:05:12Z) and transport-mode validation `7279d06d18e6` (17:06:35Z) |
| `20261225172208 20261226100000_telegram_message_outbox` | `20261226100000_telegram_message_outbox.sql` | `4ebc04a58bc7` (17:10:57Z), then schema-qualification fix `1484f28be1c7` (17:11:05Z) |

The DB version values for these four rows are later than the corresponding candidate commits, and the recorded migration names contain the exact candidate filenames. This chronology is consistent with the candidates having been applied after the relevant commits, but it does not conclusively establish which blob was deployed. The exact deployed SQL or an authoritative deployment log is still required before marking these mappings approved.

## Revised reconciliation position

The previous “unresolved” classification for the four delivery-code migrations and four Telegram migrations is now revised to **strong candidate / corroborated by Git commit history**, not “confirmed deployed SQL”. The original 62-entry Supabase history remains unchanged. No migration or database operation was performed during this follow-up.


## Major update: exact Production SQL archive recovered

A read-only Supabase query retrieved the current Production migration registry and compared all 62 version IDs against the active branch and the recovery archive.

Current counts:
- Production migration registry: **62**
- Active `test/security-pr18-phone-privacy/supabase/migrations/` files: **45**
- Exact version-prefix matches in the active directory: **31**
- Production entries without an exact active-file version prefix: **31**
- Exact SQL archive files in `recovery/production-migration-archive/supabase/recovered_migrations/`: **31**
- Unmatched Production entries remaining without a corresponding archived SQL file: **0**

The recovery branch's original 2026-12-31 snapshot contained 27 exact SQL statements recovered from Production. Four additional Production statements were retrieved directly from `supabase_migrations.schema_migrations.statements[1]` using a read-only SELECT and archived:
- `20270101103252_only_approved_couriers_see_open_orders.sql`
- `20270101103302_priced_orders.sql`
- `20270101103939_telegram_bot_order_actions.sql`
- `20270101112549_telegram_load_board.sql`

The archive's current reconciliation report is:
`supabase/recovered_migrations/CURRENT_RECONCILIATION_2027-01-01.md` on branch `recovery/production-migration-archive`.

This supersedes earlier statements in this document that the AI-team migration and later Telegram/priced-order migrations could not be found. Their exact Production SQL is now archived. The previous branch-path search did not inspect the separate `supabase/recovered_migrations/` directory, which explains the earlier false-negative.

### Important distinction

All 31 missing-version Production SQL bodies are now archived. This does **not** mean all 62 active-branch migrations have been proven byte-identical to Production, and it does not make the recovered archive a safe replay sequence. Active same-prefix files still require body comparison; dependencies and duplicate history must be reviewed. The archive is evidence, not a deployment script.

### Runtime checks for recovered features

Read-only Production checks also found:
- 7 active rows in `public.ai_agents`; `ai_tasks`, `ai_messages`, and `ai_task_results` are empty.
- No public functions with names beginning `ai_` were returned. The seven agent records are configuration, not proof of a functioning AI orchestrator.
- `public.create_priced_order(...)` exists, but `public.tariffs` currently has 0 rows.
- `public.telegram_bot_order_action(...)`, `public.board_users`, and `public.board_loads` exist; both load-board tables have 0 rows.

No database objects or rows were changed during these checks.


## CI results after recovery work

- PR branch head `79332f43bbfb9e7433672b1f6e71ecd735c645a6`:
  - Flutter checks: success.
  - Supabase SQL checks: success.
  - Staging safety gate (no database access): success.
- Recovery archive branch commit `7bd2368411e3543bc26e46adffa63095dcd525b6`:
  - Supabase SQL checks: success for the active and recovered SQL directories.

The parser checks SQL syntax only. They do not execute SQL, validate schema dependencies, verify RLS behavior, or authorize deployment.

PR #33 remains open, Draft, and unmerged.


## Active SQL body comparison: important qualification

A normalized text comparison was run for all 31 active files with exact Production version-prefix matches. After stripping comments, collapsing whitespace, trimming trailing semicolons and lowercasing:
- 20 matched under this normalization.
- 11 did not match and are listed in the recovery branch's current reconciliation report.

Not all 11 are necessarily semantic differences; punctuation/formatting can create false positives. However, several are clearly substantive:
- Production version `20261217115609` contains five helper-function REVOKE/GRANT statements, while the active file is only a comment marker.
- Production version `20261219075713` contains service-region/tariff read policies and grants omitted by the active file.
- Production version `20261219120000` contains a full null-guarded `admin_manage_order` function, while the active file is only a DO-block assertion; the function was reorganized into the preceding active file.
- The active `restrict_operator_order_actions` and `enforce_active_service_city_parent_region` files contain additional behavior beyond the recorded Production SQL.

The full flagged-file list and evidence are in:
`supabase/recovered_migrations/CURRENT_RECONCILIATION_2027-01-01.md` on branch `recovery/production-migration-archive`.

**Conclusion:** the 62 Production registry rows now all have corresponding active-version files or exact archived SQL, but not all active files are proven identical to their Production statements. The 11 flagged files must be reconciled before using the repository as a faithful Production replay sequence.
