# Telegram webhook retry recovery — test branch

Branch: `test/telegram-webhook-retry-recovery`

## Change

The webhook uses a durable, leased claim lifecycle rather than a permanent boolean claim:

1. `claim_telegram_update_v2` creates a processing claim with a unique fencing token and a 10-minute lease.
2. A duplicate update already completed is acknowledged with HTTP 200.
3. An update with an active lease returns HTTP 503, so Telegram retries rather than treating an in-flight update as completed.
4. A processing failure calls `release_telegram_update_v2` with the exact update ID and fencing token. A successful release makes the claim immediately reclaimable.
5. If release itself fails, the original 10-minute lease expires and a later Telegram retry can reclaim the update.
6. Successful processing calls `complete_telegram_update_v2`. The update is then permanently deduplicated.
7. Claim tokens prevent an older worker from completing or releasing a newer worker's claim.

## Duplicate-order protection

The original Production `telegram_bot_create_order` function had no idempotency key. A database commit followed by a lost HTTP response could therefore lead to duplicate orders on a retry.

The test branch adds:
- `telegram_order_requests`, keyed by Telegram `update_id`;
- an updated `telegram_bot_create_order(..., p_update_id)` overload that records the result in the same database transaction as order and contact creation;
- retry behavior that returns the original stored order result for the same Telegram update;
- a chat-ID check so the same update key cannot be reused across Telegram accounts.

The Edge Function now passes the Telegram update ID into order creation and allows a failed RPC to reach the webhook retry handler instead of swallowing the error and clearing the customer's order session.

## Regression coverage

Deno tests cover:
- claim RPC name, update ID, and returned fencing token;
- active-lease response (503);
- already-completed response (200);
- invalid claim response (400);
- completion RPC arguments;
- release RPC arguments and HTTP 503;
- release RPC failure logging and lease-expiry fallback;
- completion RPC failure behavior (503 without releasing a possibly completed side effect);
- reuse of the same update ID for repeated order RPC attempts;
- rejection of invalid order idempotency keys.

SQL integration assertions are in `supabase/tests/telegram_webhook_retry.sql`. They cover the claim lease lifecycle, stale fencing-token rejection, and presence of the idempotent order-request table/function signature. The script runs inside a transaction and rolls back. It has not yet been executed against a disposable database.

## Important limitations and integration prerequisites

- The migration `20261226153000_telegram_webhook_leases.sql` assumes `public.telegram_processed_updates` already exists.
- The migration `20261226160000_telegram_order_idempotency.sql` assumes the Telegram schema and `telegram_bot_create_order` prerequisites already exist.
- The default GitHub `main` branch does not contain the Telegram schema/migration chain. Production currently has Telegram migrations recorded under different version/name pairs. Reconcile this history before creating a production PR or applying migrations.
- The Supabase project currently has no development branches. Creating one may incur usage charges; no branch was created.
- The SQL integration script has not been run against a disposable Supabase database. Deno tests and source checks do not replace database integration tests.
- This remains at-least-once processing, not a guarantee of exactly-once external side effects. Other side-effecting handlers (for example courier acceptance, registration, and Telegram message delivery) need their own idempotency review. The order-creation RPC is now protected by update ID in this test branch.
- The 10-minute lease is a recovery bound, not a processing timeout. An operation running longer than the lease may be reclaimed; fencing tokens prevent a stale worker from completing/releasing a newer claim but cannot undo side effects it already performed.

## Safety boundary

No Production Supabase SQL, migration, Edge Function deployment, webhook registration, or Telegram API action was performed. Changes remain isolated to this GitHub test branch.
