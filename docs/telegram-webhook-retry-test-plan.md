# Telegram webhook retry recovery — test branch

Branch: `test/telegram-webhook-retry-recovery`

## Change

When Telegram webhook update processing fails after the update has been claimed:

1. Call the existing `release_telegram_update(p_update_id)` RPC so a later delivery is not rejected as a duplicate.
2. Return HTTP 503 so Telegram retries the webhook delivery.
3. Log an RPC-release failure without exposing internal details in the response.

The production Supabase function currently has the claim RPC and the release RPC available. The release RPC is restricted to `service_role` and uses an empty `search_path`.

## Regression coverage

- Verifies that the failure path calls `release_telegram_update` with the exact update ID.
- Verifies that the handler returns HTTP 503 after processing failure.
- Verifies that a release-RPC failure is logged and still returns HTTP 503.

CI workflow: `.github/workflows/telegram-webhook-tests.yml`.

## Important integration prerequisite

The current default GitHub `main` branch does not contain the Telegram database migrations or the deployed Edge Function source. This test branch adds the Edge Function source snapshot from the deployed function and the focused retry fix, but it does not recreate the Telegram schema or migration history. Before a production PR/deployment, reconcile the Telegram migration chain and confirm that the deployed database still has the expected `telegram_processed_updates` table and `release_telegram_update` function.

## Safety boundary

No Production Supabase SQL, migration, Edge Function deployment, webhook registration, or Telegram API action was performed. This branch is isolated for review and regression testing only.
