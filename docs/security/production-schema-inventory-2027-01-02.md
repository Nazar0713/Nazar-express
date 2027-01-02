# Production schema inventory and security review — 2027-01-02

## Scope and safety

This report records read-only metadata from the Production Supabase project for baseline planning. No row contents, personal data, credentials, or secret values were queried or copied. No Production or staging database changes were made.

- Production project ref: `gngzbkqmgmouelsvtjqo`
- Approved staging project ref: `ehjrgbbswebiqfyuwbmm`
- Separate staging project `lmzadwexvlpwvgdovhmc` was not accessed.
- Approved staging currently has no `public` tables and only migration `20270101045944`.

## Production inventory

Read-only catalog inventory:

| Object | Count |
|---|---:|
| public tables | 27 |
| public functions | 44 |
| public RLS policies | 21 |
| public triggers | 8 |
| public indexes | 58 |
| public sequences | 5 |
| public enum types | 3 |

Enums:
- `app_role`: customer, courier, admin
- `courier_review_status`: pending, approved, rejected
- `order_status`: pending, assigned, picked_up, in_transit, awaiting_confirmation, completed, cancelled, failed

All 27 public tables have RLS enabled. Seventeen tables have no table-specific RLS policies and have no grants to `anon`, `authenticated`, or `PUBLIC`; their current access is therefore service-side only under the grants inspected.

The `service_regions` table has an `anon` SELECT grant, but its inspected SELECT policy is scoped to `authenticated`; review this grant as part of hardening and keep the baseline's effective access intentional.

Storage:
- Private bucket: `parcel-photos`
- Authenticated INSERT policy restricts uploads to the caller's own folder.
- SELECT policy permits the owner-folder user or an order participant/admin under the inspected order relation.

Auth:
- `auth.users` has an `AFTER INSERT` trigger calling `public.handle_new_user()`.
- `handle_new_user()` is SECURITY DEFINER with `search_path=public`, unlike the other inspected SECURITY DEFINER functions that use an empty search_path. Review and harden before treating this as an approved baseline definition.

## Edge Functions

Five active functions were listed:
- `nazar-telegram-bot` — verify_jwt=false; webhook validates `x-telegram-bot-api-secret-token`; registration route checks `x-admin-secret`.
- `nazar-board` — verify_jwt=false; webhook validates Telegram's secret-token header.
- `nazar-market` — verify_jwt=false; webhook validates Telegram's secret-token header.
- `telegram-link` — verify_jwt=true; validates the caller session with Supabase Auth.
- `nazar-mini` — verify_jwt=false; validates Telegram WebApp initData using HMAC and checks age.

The public webhook endpoints are not automatically unsafe solely because verify_jwt is false: their Telegram webhook secret checks are present in the inspected source. Keep these checks mandatory. Further review should test malformed headers, replay/idempotency, rate limits, and admin-secret rotation. The mini-app initData age check rejects stale data; consider also explicitly rejecting implausibly future auth_date values.

## Security Advisor findings

The Supabase security check completed and reported:
- Leaked-password protection is disabled.
- 22 SECURITY DEFINER functions are executable by authenticated users.

The second finding is not automatically a vulnerability: many RPCs are deliberately callable by authenticated clients and must enforce authorization internally. However, each exposed function needs an explicit role/ownership guard test. Do not blanket-revoke function access without checking app dependencies.

Other confirmed items:
- `confirm_delivery_code(uuid,text)` compares a 4-digit code using SHA-256. Replace with a keyed HMAC design using a dedicated versioned Vault secret, bounded attempts, expiry, fail-closed behavior, and rotation tests before enabling the delivery-code feature.
- Current `admin_manage_order` denies operator cancel/fail actions and requires a staff role; preserve this final-state behavior.
- Current courier availability and assignment functions require approved courier status; preserve these stronger live protections.
- Tariffs table currently has no rows. Pricing cannot be treated as operational until tariff data is intentionally configured in a controlled environment.

## Baseline decision

This inventory is evidence for preparing a clean schema baseline, not a runnable migration. Do not replay the 31 recovered Production SQL files as a batch, do not copy Production data, and do not mark recovered statements as applied. Reconcile all 11 historical migration mismatches and review current function/policy/grant definitions before authoring a baseline.

No migrations were applied by this review. No Production writes were performed.
