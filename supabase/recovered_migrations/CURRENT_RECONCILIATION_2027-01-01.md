# Current Production migration recovery reconciliation

Date: 2027-01-01

## Read-only evidence

- Production Supabase project: `gngzbkqmgmouelsvtjqo`.
- Current Production migration registry: **62 records**.
- Current PR/test branch `test/security-pr18-phone-privacy` has **45** files in `supabase/migrations/`.
- **31** Production version IDs have an exact version-prefix match in that active migration directory.
- The other **31** Production records now have corresponding SQL files in `supabase/recovered_migrations/`.
- The archive contains **31 SQL files** after this update.
- The four newest Production migration statements were retrieved directly using a read-only SELECT from `supabase_migrations.schema_migrations.statements[1]`, then archived under their exact Production version/name.

The reconciliation was computed by comparing the live migration registry versions against the first 14 digits of filenames in the active and recovered directories. No migration was applied, marked as applied, renamed in the active directory, or removed.

## Four newly recovered Production SQL statements

| Version | Recorded name | Archived file |
|---|---|---|
| `20270101103252` | `only_approved_couriers_see_open_orders` | `20270101103252_only_approved_couriers_see_open_orders.sql` |
| `20270101103302` | `priced_orders` | `20270101103302_priced_orders.sql` |
| `20270101103939` | `telegram_bot_order_actions` | `20270101103939_telegram_bot_order_actions.sql` |
| `20270101112549` | `telegram_load_board` | `20270101112549_telegram_load_board.sql` |

These four files preserve the SQL statement text returned by the Production migration registry. The archive adds provenance comments only. They are stored outside `supabase/migrations/` and must not be treated as runnable migrations.

## Important SQL observations

1. `only_approved_couriers_see_open_orders` replaces `public.is_active_courier()` so it requires courier role/capability, approved review status, and availability. This is a material security behavior that must be compared with the current live function and app expectations.
2. `priced_orders` defines `public.create_priced_order(...)`, reads an active row from `public.tariffs`, calls `public.create_order(...)`, calculates a price from base price, included weight and extra kilogram price, and writes `orders.price_uzs`.
3. `telegram_bot_order_actions` is a SECURITY DEFINER RPC granted only to `service_role`. It sets request JWT claims for the linked Telegram user, then delegates to the existing customer-cancel or delivery-status RPC.
4. `telegram_load_board` creates `public.board_users` and `public.board_loads`, enables RLS, and revokes direct API-role table access.

These observations describe the archived SQL text, not an independent proof of current runtime behavior. The functions/tables should be inspected read-only in Production and the separate test project before any future change.

## Historical 58-record snapshot

The original 2026-12-31 archive README and reconciliation report recorded 58 Production migration rows and 27 missing-version SQL files. The current Production registry has four additional rows dated 2027-01-01. The four newly archived files above extend the earlier 27-file archive to 31 files and reconcile the current registry to 62 records.

## Remaining validation

- Active same-prefix files are not automatically byte-identical to the statements recorded in Production. Compare their SQL bodies before replay or deployment.
- Keep the two separate `super_admin_order_history_soft_delete` records distinct. Their SQL bodies are similar but not identical.
- The current migration registry and SQL archive do not create a schema-only baseline for the empty security-test project.
- The archived SQL must be syntax-checked and dependency-reviewed separately; the existing SQL CI workflow does not automatically include `supabase/recovered_migrations/`.
- Runtime behavior, function grants, RLS policies, trigger wiring, and schema dependencies still require a read-only inventory and isolated test coverage.

## Safety boundary

- Production and the security-test project were not modified.
- Do not copy recovered SQL into `supabase/migrations/` or run it as a batch.
- Do not mark migrations as applied or alter migration history.
- Do not merge PR #33 or apply any Production migration without explicit user approval after isolated validation.


## Read-only Production runtime inventory

A separate SELECT-only inspection checked whether the objects described by the four newest recovered migrations exist in the current Production schema:

| Object | Runtime result |
|---|---|
| `public.is_active_courier()` | Exists |
| `public.create_priced_order(...)` | Exists |
| `public.telegram_bot_order_action(bigint,uuid,text)` | Exists |
| `public.board_users` and `public.board_loads` | Both exist |
| `public.tariffs` | Exists; current row count is 0 |
| `public.ai_agents`, `ai_tasks`, `ai_messages`, `ai_task_results` | All exist |
| AI agent rows | 7 configured agents, all marked active |
| AI task/message/result rows | 0 in each table |
| Public functions named `ai_%` | No matching functions returned |

### Product implications

- The seven AI agent records are present in Production, but this alone does not mean the agents are executing or coordinating. The inspected AI migration creates the four tables, RLS/grants, indexes, and seven agent records; it does not create AI orchestration RPCs. The current public schema query returned no `ai_%` functions, and task/message/result tables are empty.
- All seven agent records currently store the model string `gpt-6.3-astra`. This is a database configuration value only; it does not prove that the runtime's OpenAI API integration supports or successfully invokes that model identifier.
- The priced-order RPC exists, but the `tariffs` table currently has zero rows. The priced-order flow therefore needs a valid active tariff before it can create a priced order.
- Telegram load-board tables exist and currently contain zero rows. This is consistent with an unused/empty board state, not proof that the Telegram bot workflow is fully operating.

These were read-only object-existence and row-count checks. No table data was inserted, updated, or deleted.


### Function-definition and permission cross-check

Read-only `pg_get_functiondef` output was compared with the four newest archived statements:
- `public.is_active_courier()`: live definition matches the recovered statement's approval + availability checks.
- `public.create_priced_order(...)`: live definition matches the recovered price calculation and calls `public.create_order`.
- `public.telegram_bot_order_action(...)`: live definition matches the recovered Telegram action wrapper.

Permission checks returned:
- `authenticated` can execute `create_priced_order`.
- `service_role` can execute `telegram_bot_order_action`; `authenticated` cannot.
- `service_role` has SELECT/INSERT/UPDATE/DELETE on both load-board tables; `authenticated` has none.

This is strong runtime corroboration for the three function migrations. The load-board tables were confirmed to exist and have zero rows; their current structure was not exhaustively compared column-by-column in this pass.


## Active-file SQL body comparison

A read-only comparison was then made for the 31 active-branch files whose 14-digit filename prefixes match Production migration versions. For each version, the Production `statements[1]` text was compared with the current branch file after removing SQL comments, collapsing whitespace, trimming trailing semicolons, and lowercasing.

- **20 of 31** matched under that normalization.
- **11 of 31** did not match under that normalization and require manual review.
- This is a textual normalization check, not an AST/semantic-equivalence proof. Some mismatches may be formatting-only; others are demonstrably substantive.

### Files flagged for manual review

| Production version | Active branch file | Observed concern |
|---|---|---|
| `20261217115609` | `tighten_auth_helper_function_permissions.sql` | Production statement contains five REVOKE/GRANT statements. The active file is a comment-only historical marker. This is a definite content mismatch. |
| `20261219075713` | `admin_manage_service_regions_and_tariffs.sql` | Production includes public read policy/grants for service regions and authenticated read policy/grant for tariffs. Active file omits these read policies/grants. Material behavior difference. |
| `20261219115909` | `admin_manage_orders.sql` | Production version lacks the explicit null-action guard present in the active file; function body formatting also differs. |
| `20261219120000` | `guard_null_admin_order_action.sql` | Production migration contains a full `admin_manage_order` function definition with null-action guard. Active file is a DO-block assertion that checks whether the guard exists. Historical implementation has been reorganized across files. |
| `20261219192112` | `create_super_admin_staff_hierarchy.sql` | SQL text differs; manual review required for membership constraints, policies and helper functions. |
| `20261219194751` | `enforce_admin_staff_permissions_and_audit.sql` | SQL text differs, including the staff-role helper and `admin_manage_order` implementation. Manual authorization review required. |
| `20261219195209` | `optimize_admin_membership_and_audit_policies.sql` | Difference appears limited to line formatting in the compared policy expression; retain as a textual mismatch until AST comparison. |
| `20261219195338` | `restrict_operator_order_actions.sql` | Active file contains additional operator-role restrictions for cancel/fail actions. This is a behavior difference requiring policy review against the later PR #33 operator-cancellation change. |
| `20261219195418` | `add_admin_courier_availability_control.sql` | Function body differs; manually compare authorization and courier-review checks before any replay. |
| `20261219195724` | `pin_approved_courier_helper_search_path.sql` | Compared difference appears to be punctuation spacing around a grant statement; likely formatting-only, but not marked exact. |
| `20261219195839` | `enforce_active_service_city_parent_region.sql` | Active file contains additional region-deactivation cascade and city-read policy statements beyond the Production statement. Material scope difference. |

### Deployment implications

1. Do not treat all 31 same-prefix active files as exact copies of Production.
2. The comment-only helper-permissions marker must not be used to reconstruct the Production grant state; use the archived Production SQL.
3. The service-region/tariff read-policy difference can affect app catalog visibility and needs a deliberate final policy.
4. The admin-order history shows a migration reorganization: Production stored the full null-guarded function in version `20261219120000`, while the active branch places the function in the preceding file and leaves an assertion in the later file.
5. The operator action and service-city migrations contain behavior differences, not just file naming differences.

The remaining 20 normalized matches are still not byte-identity proofs. This comparison does not authorize replay or deployment.
