# Telegram webhook retry recovery — test branch

Branch: `test/telegram-webhook-retry-recovery`

## Change

The webhook now uses a durable, leased claim lifecycle rather than a permanent boolean claim:

1. `claim_telegram_update_v2` creates a processing claim with a unique fencing token and a 10-minute lease.
2. A duplicate update already completed is acknowledged with HTTP 200.
3. An update with an active lease returns HTTP 503, so Telegram continues retrying rather than treating an in-flight update as completed.
4. A processing failure calls `release_telegram_update_v2` with the exact update ID and fencing token. A successful release makes the claim immediately reclaimable.
5. If release itself fails, the original 10-minute lease expires and a later Telegram retry can reclaim the update.
6. Successful processing calls `complete_telegram_update_v2`. The update is then permanently deduplicated.
7. Claim tokens prevent an older worker from completing or releasing a newer worker's claim.

Legacy rows are backfilled as processed. The old claim/release RPCs are retained for compatibility; the new Edge Function uses only the v2 lifecycle.

## Regression coverage

Deno tests cover:
- claim RPC name, update ID, and returned fencing token;
- active-lease response (503);
- already-completed response (200);
- invalid claim response (400);
- completion RPC arguments;
- release RPC arguments and HTTP 503;
- release RPC failure logging and lease-expiry fallback;
- completion RPC failure behavior (503 without releasing a potentially completed side effect).

SQL integration assertions are in `supabase/tests/telegram_webhook_retry.sql`. They cover active claims, early release, completion/deduplication, expired-lease reclamation, fencing-token rotation, and rejection of stale tokens. The script runs inside a transaction and rolls back.

CI workflow: `.github/workflows/telegram-webhook-tests.yml`.

## Important limitations and integration prerequisites

- The SQL migration `20261226153000_telegram_webhook_leases.sql` assumes `public.telegram_processed_updates` already exists. The default GitHub `main` branch does not contain the Telegram schema/migration chain, so this migration cannot be safely applied to a clean database until that chain is reconciled.
- The SQL integration script has not been run against a disposable Supabase database. Deno tests and source checks do not replace database integration tests.
- This is at-least-once retry handling, not a guarantee of exactly-once business side effects. If an update performs an external or non-idempotent action and the completion RPC then fails, a later lease retry may repeat that action. Critical business RPCs (especially order creation) should accept a Telegram update idempotency key before production rollout.
- The 10-minute lease is a recovery bound, not a processing timeout. An operation that runs longer than the lease may be reclaimed; fencing tokens prevent a stale worker from completing/releasing a newer claim, but cannot undo side effects it already performed.

Before any production PR/deployment, reconcile the Telegram migration chain, run the SQL test against a disposable/staging database, and add idempotency protection to non-repeatable business operations.

## Safety boundary

No Production Supabase SQL, migration, Edge Function deployment, webhook registration, or Telegram API action was performed. The changes are isolated to this GitHub test branch.
