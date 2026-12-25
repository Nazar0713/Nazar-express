# Nazar Express — Telegram delivery setup

This guide is required before Telegram messages can be sent from the production project. Never commit secrets to GitHub or paste them into chat.

## 1. Deploy the Edge Functions

Deploy these functions from this branch after its database migrations have been reviewed:

- `telegram-link` — authenticated user account linking, status and unlink.
- `nazar-telegram-bot` — Telegram webhook and private /help, /status and /order commands.
- `nazar-telegram-admin` — authenticated administrator controls.
- `telegram-dispatch` — private outbox worker; requires the dispatch header secret.
- `telegram-notify` — legacy admin-group event sender retained for compatibility.

The Supabase config sets webhook/dispatcher functions to `verify_jwt = false` because they validate their own secret headers. The link and admin functions keep JWT verification enabled.

## 2. Configure Edge Function secrets

In Supabase Dashboard → Edge Functions → Secrets, set:

- `TELEGRAM_BOT_TOKEN` — token from BotFather.
- `TELEGRAM_WEBHOOK_SECRET` — a random secret for Telegram's webhook header.
- `TELEGRAM_BOT_USERNAME` — bot username without the @ sign.
- `TELEGRAM_DISPATCH_SECRET` — a separate random secret used only by the database dispatcher.
- Optional legacy admin-group sender: `TELEGRAM_ADMIN_CHAT_IDS` and `NAZAR_TELEGRAM_HOOK_SECRET`.

Supabase supplies `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` to Edge Functions. Do not copy the service-role key into Flutter, GitHub source, or a public document.

## 3. Store the dispatcher secret in Vault

Use the same value that was entered as `TELEGRAM_DISPATCH_SECRET`, but store it in Vault under the name `telegram_dispatch_secret`:

```sql
select vault.create_secret('PASTE_THE_SAME_RANDOM_SECRET_HERE', 'telegram_dispatch_secret');
```

The value is a placeholder in this document. Replace it only inside the private Supabase SQL Editor. Do not share it in chat or commit it.

## 4. Schedule retry processing

The database trigger wakes the dispatcher immediately for new jobs. The cron job below retries failed or interrupted jobs and processes jobs that were queued while the dispatcher secret was not configured.

Run this once in the Supabase SQL Editor after the Vault secret exists:

```sql
select cron.schedule(
  'nazar-telegram-dispatch',
  '* * * * *',
  $job$
    select net.http_post(
      url := 'https://gngzbkqmgmouelsvtjqo.supabase.co/functions/v1/telegram-dispatch',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-dispatch-secret',
        (select decrypted_secret
           from vault.decrypted_secrets
          where name = 'telegram_dispatch_secret')
      ),
      body := '{}'::jsonb,
      timeout_milliseconds := 10000
    );
  $job$
);
```

The schedule runs once per minute. Do not create a second job with a different name. Check the Supabase Cron Jobs page for successful runs.

The dispatch secret is present in the short-lived pg_net request queue while a request is waiting. Keep direct database login access limited to trusted administrators; anon and authenticated app roles must not receive access to pg_net's internal queue.

## 5. Register the Telegram webhook

After the secrets and functions are configured, open the Admin app → Telegram bot boshqaruvi → Webhookni qayta ulash. Then check that the bot username and webhook status appear without an error.

A test message can be sent from the same admin card after entering the bot's private chat ID. The chat ID is not saved in the audit log.

## 6. User account linking

A signed-in user opens Profile → Telegram akkauntini bog‘lash, then opens the one-time link in a private Telegram chat and presses Start. The link expires after 10 minutes; only its SHA-256 hash is stored. The user can unlink the account from the same profile card.

## 7. Privacy and delivery behavior

- New-order Telegram messages go only to couriers who linked Telegram. Availability and administrator review status do not change who receives the notification.
- Customer order updates go only to the linked customer account.
- Telegram messages contain the notification title/body only. They must not include phone numbers, exact addresses or GPS coordinates.
- The outbox retries temporary failures with increasing delays and stops after five attempts. Permanent failures are visible in the Admin Telegram queue.
- The bot only answers private chats. /status and /order return order status and tracking code only when the linked Telegram account belongs to the customer or assigned courier.
- The outbox, wake-up signal, link tables and admin settings must remain inaccessible to anon/authenticated roles. The Edge Functions use the service-role key only on the server.

## 8. Android background push notifications

This repository currently has no Firebase Messaging dependency or Android Firebase configuration. The in-app Realtime notification feed and Telegram channel can be used after setup, but background Android push notifications cannot be verified or enabled until a Firebase project and its Android app configuration are supplied.
