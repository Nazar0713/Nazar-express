# AI Agent Architecture — Staging Discovery

Date: 2026-12-30
Branch: `ai/agent-team-architecture`

## Read-only staging inspection

Target: Supabase project `lmzadwexvlpwvgdovhmc` (`nazar_express_staging`).

The read-only schema inspection returned:
- No base tables in the `public` schema.
- No `public` RLS policies.
- No `public` triggers.
- No inspected `public.accept_order` or `public.handle_new_user` functions.

Migration history currently contains only:
- `20261228024124_restrict_rls_auto_enable_execute`

Edge Functions: none deployed.

Extension inventory reports `pgmq` and `pg_cron` as available extensions, but their `installed_version` values are null. They are not currently enabled in this staging database. `pg_net` is likewise listed with no installed version. Do not assume queue or scheduler functionality is ready until explicitly enabled and verified in staging.

## Consequence

The staging database does not currently have the baseline application schema needed by the customer/courier/admin apps, and therefore is not ready for AI task tables or agent workers.

This confirms the schema-baseline blocker already described in the existing backend audit work. Building the AI tables now would create an isolated, misleading subsystem without the underlying app data model.

## Safe next step

1. Reconcile the complete canonical baseline schema and migration order from repository migrations and existing PRs.
2. Resolve migration timestamp collisions and identify the correct staging bootstrap path.
3. Rebuild/verify the application schema in staging through reviewed migrations only.
4. Re-run read-only schema, RLS, function and extension checks.
5. Only then add the AI task ledger, queue and supervisor worker.

No schema changes, extension enables, Edge Function deployments, or Production operations were performed during this inspection.
