# Nazar Express — Phase 1 schema blockers and migration order

Date: 2026-12-28
Status: engineering review; no baseline DDL applied.

## Confirmed staging state
- Project: `nazar_express_staging` (`lmzadwexvlpwvgdovhmc`), ACTIVE_HEALTHY.
- Before the security hardening migration, `public` had 0 base tables and 0 enum types.
- Migration history was empty before the hardening migration.
- The only known public function was `public.rls_auto_enable()`, used by the `ensure_rls` event trigger.

## Confirmed security fix
The staging migration `restrict_rls_auto_enable_execute` was applied successfully.
The function ACL now contains only `postgres` and `service_role`; PUBLIC, anon and authenticated no longer have EXECUTE.
Supabase security checks no longer report the anon/authenticated SECURITY DEFINER exposure.
Remaining warning: leaked password protection is disabled in Supabase Auth.

## Schema cannot yet be safely bootstrapped
The repository contains application migrations and RPC functions, but no complete baseline DDL for the core application schema. The following dependencies are referenced by later migrations and therefore must exist before those migrations can run:

- Enums: `app_role`, `order_status`, `courier_review_status` (and route/tariff type definitions where required).
- Core tables: `profiles`, `orders`, `order_contacts`, `order_events`, `notifications`, `delivery_codes`, `service_regions`, `service_cities`, `tariffs`.
- Functions/helpers: `is_admin()`, `is_active_courier()`, profile bootstrap trigger/function, and any RPC dependencies.
- Required columns differ across migration generations; examples include `profiles.is_available`, `courier_enabled`, `courier_review`; notification migrations use `recipient_id`, `notification_type`; order functions expect `tracking_code`, `price_uzs`, `updated_at`.
- Foreign keys, defaults, indexes, check constraints, enum labels and nullability are not fully established by the current repo evidence.

## Migration ordering hazards
1. The early RLS migration expects profiles/orders/order_contacts and enums to exist.
2. The canonical RLS policy migration also expects notifications, service_regions, tariffs, helper functions and the expected column names.
3. The 2026-12-20 migration temporarily disables delivery-code confirmation; the 2026-12-21 migration restores it. They must be executed in order, not selected independently.
4. The restored delivery code is 8 hexadecimal characters, expires after 48 hours and has a five-attempt limit in the inspected migration. This does not match the earlier product request for a 4-digit numeric code; a 4-digit design requires a stronger rate-limit/lockout design before changing it.
5. The 2026-12-21 hardened create_order function expects an existing profiles row and depends on is_admin(); it writes to orders, order_contacts and delivery_codes.
6. Service region/tariff migrations alter and grant access on tables but do not create their baseline tables.
7. Admin hierarchy migration depends on profiles and auth users, and includes a guarded bootstrap that must not be blindly executed without verifying intended admin identity.

## Next safe engineering sequence
1. Obtain/confirm intended schema contract from the app and every migration.
2. Define enums, tables, constraints, indexes, triggers and helper functions in one ordered baseline migration.
3. Add deterministic test fixtures with no real personal data.
4. Run SQL parsing/static review and migration-order checks on a disposable database branch.
5. Apply only to staging after tests pass; then run RLS role-matrix tests and RPC integration tests.
6. Confirm the delivery-code product decision (8-hex vs 4-digit) and pricing/cash ledger requirements before finalizing order schema.

## Safety record
- No core tables, enums, RLS policies or table grants were created or changed by this review.
- No Production or main branch changes.
- No PR merge.
