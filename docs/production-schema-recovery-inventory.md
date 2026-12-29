# Nazar Express — Production schema recovery inventory

Date: 2026-12-30
Branch: `backend/production-schema-catalog`
Status: read-only catalog inventory; NOT a restorable baseline migration.

## Safety boundary

- Source inspected: Production Supabase project, read-only catalog queries only.
- Target intended for later validation: `nazar_express_staging`.
- No application data, auth users, phone numbers, order records, Telegram identifiers, API keys, or secrets were exported.
- No DDL, DML, grants, RLS, function, extension, Auth, or Edge Function changes were made.
- Production was not modified.
- This document is evidence for schema recovery; it is not permission to apply SQL.

## Verified catalog counts

Production catalog inspection on 2026-12-30 returned:

| Object | Count |
|---|---:|
| Public base tables | 20 |
| Public tables with RLS enabled | 20 |
| Public RLS policies | 21 |
| Public non-internal triggers | 8 |
| Public functions | 42 |
| Public enum types | 3 |
| Recorded Supabase migrations | 58 |

The public tables observed are:

- `profiles`
- `orders`
- `order_contacts`
- `order_events`
- `delivery_codes`
- `notifications`
- `service_regions`
- `service_cities`
- `tariffs`
- `admin_memberships`
- `admin_audit_logs`
- `ai_agents`
- `ai_tasks`
- `ai_messages`
- `ai_task_results`
- `telegram_chat_links`
- `telegram_link_tokens`
- `telegram_processed_updates`
- `telegram_bot_sessions`
- `telegram_message_outbox`

Enum types observed:

- `app_role`: customer, courier, admin
- `courier_review_status`: pending, approved, rejected
- `order_status`: pending, assigned, picked_up, in_transit, awaiting_confirmation, completed, cancelled, failed

Installed extensions observed include pg_cron, pg_net, pgcrypto, pg_stat_statements, supabase_vault, uuid-ossp, and plpgsql. Extension installation/configuration must be checked separately before any restore.

## Staging comparison

Earlier read-only inspection of `nazar_express_staging` found:

- 0 public base tables
- 0 public RLS policies
- 0 public triggers
- 0 deployed Edge Functions
- 1 migration ledger entry

Therefore, applying the existing incremental migration sequence to the empty staging project is unsafe: many migrations depend on pre-existing tables, types, helper functions, and policies.

## Important behavior requiring explicit compatibility review

- Live database functions include both 4-digit delivery-code validation and a no-code courier completion path. Their relationship must be reviewed against the intended release behavior before staging is declared compatible.
- Existing production AI tables contain an older 7-agent registry. The 13-agent design must be introduced as a controlled follow-up migration, not by replacing or deleting existing AI records.
- Existing SQL migration history contains duplicate timestamp prefixes and naming/version mismatches. Migration ordering must be reconciled before a baseline is marked canonical.
- Function EXECUTE grants, table grants, RLS policies, trigger functions, Auth triggers, and private schemas still require a complete extraction and review.

## Remaining work before a baseline can be called complete

1. Extract every table definition, constraint, index, sequence/identity, default, and FK without selecting row data.
2. Extract all 42 function definitions and their EXECUTE ACLs.
3. Extract all 21 policies, 8 triggers, trigger-function definitions, table privileges, and Auth trigger wiring.
4. Reconcile the 58 production migration-ledger entries with repository migrations and open PR history.
5. Produce a deterministic baseline SQL migration in this branch.
6. Validate it in a disposable PostgreSQL/Supabase test environment first.
7. Only after a successful dry run, apply the reviewed baseline to the empty staging project and compare the resulting catalog to Production.

## Current decision

The Production schema is a viable read-only reference for reconstructing the missing baseline. The schema extraction is not yet complete, and no restore SQL has been applied. Do not merge this branch or deploy any migration until the dry-run and security checks pass.
