# Nazar Express AI Team — Phase 0 Implementation Gate

Date: 2026-12-30
Related PR: #49
Status: Documentation and read-only discovery only. No database changes authorized or performed.

## Verified blockers

The staging database `lmzadwexvlpwvgdovhmc` is active, but the read-only inspection found zero base tables, zero public policies, zero public triggers and zero checked public application RPCs. The migration history contains only `20261228024124_restrict_rls_auto_enable_execute`. There are no deployed Edge Functions.

The repository's main branch contains many incremental migrations, but the canonical core schema source for `profiles`, `orders`, `order_contacts`, `delivery_codes`, `notifications`, `order_events`, `service_regions`, `service_cities` and `tariffs` was not identified in the checked migration set. Several migrations alter or secure those objects rather than create them.

## Confirmed dependency findings

1. `20261219130728_optimize_rls_auth_checks_and_catalog_policies.sql` expects core tables, `app_role`, `order_status`, `is_admin()` and `is_active_courier()` to exist.
2. `20261219022154_remove_duplicate_order_read_policies.sql` removes earlier policies. It must not be run without confirming the canonical policies are already present.
3. `20261219075713_admin_manage_service_regions_and_tariffs.sql` expects `service_regions`, `tariffs` and `is_admin()`.
4. `20261221130000_align_courier_visibility_and_notifications.sql` expects core order/profile/notification objects and `is_approved_available_courier()`.
5. `20261221150000_restrict_direct_order_inserts.sql` removes direct INSERT permissions and assumes validated `create_order` is available.
6. `20261221150000_super_admin_order_history_soft_delete.sql` alters `orders` and expects `admin_audit_logs`, `is_super_admin()` and staff authorization helpers.
7. Two migrations share timestamp prefix `20261221150000`; migration order must be made deterministic before applying the chain.

The detailed migration dependencies still require a complete inventory. These findings are sufficient to block applying the current chain to an empty staging project.

## Agent architecture decision

Do not create the 13-agent tables or deploy the supervisor yet. Agent storage would depend on the same private-schema, RLS, authorization, audit and migration conventions that are currently unverified.

When the baseline is resolved, the first runtime milestone remains deliberately small:
- private task ledger and append-only task events;
- one durable queue and one bounded worker;
- supervisor routing to one read-only diagnostic agent;
- idempotency, lease/retry, dead-letter, trace and budget controls;
- no business write tools and no customer PII in prompts/logs.

## Work required to unblock

1. Find the original database schema snapshot or reconstruct a canonical baseline from a trusted source (historical Supabase schema export, backup, or verified app-era migration set).
2. Compare that baseline against Flutter/Admin code and every migration's referenced tables, columns, enum values, constraints, indexes, functions and triggers.
3. Resolve duplicate migration timestamp and policy/function replacement order.
4. Dry-run the complete migration chain against a disposable PostgreSQL database.
5. Present a staging-only migration plan for explicit approval.
6. Apply only after approval, then run schema, RLS, grants, RPC, role matrix and delivery-flow tests.

## Do not do

- Do not infer missing table definitions from a handful of Flutter queries.
- Do not fabricate enum values, foreign keys, defaults or RLS policies.
- Do not enable extensions or apply migrations as a shortcut.
- Do not touch Production or merge PRs #33, #40, #47, #48 or #49 as a substitute for staging validation.

## Acceptance criteria

Phase 0 is complete only when a canonical baseline is source-backed, the migration chain is deterministic and dry-run passes on a disposable database. Until then, AI implementation is blocked by design, not by lack of agent prompts.
