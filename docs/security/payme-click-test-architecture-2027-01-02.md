# Payme + Click payment architecture and security plan

Status: design/preparation only. No database migration, provider credential, Edge Function deployment, or live payment has been created.
Target branch: feature/payment-test-architecture
Target Supabase test project: ehjrgbbswebiqfyuwbmm (Nazar Express Security Test)
Production project: gngzbkqmgmouelsvtjqo — explicitly out of scope.

## 1. Goals and non-goals

Goals:
- One internal payment model for Payme and Click.
- Provider-specific adapters; Flutter never calculates or asserts the payable amount.
- Server-authoritative pricing from an active tariff.
- Authenticated provider callbacks, idempotent state transitions, audit trail and reconciliation.
- Test-only credentials and endpoints, isolated from Production.

Non-goals:
- No Production schema, secrets, settings, app release or transactions.
- No real card data collection by Nazar Express.
- No marking an order paid from a Flutter return/deep link.
- No automatic refunds or courier dispatch based only on a client-side success screen.

## 2. Current blockers found in the project

- The PR #33 branch has no Supabase Edge Functions directory and no Payme/Click integration files yet.
- Existing Production orders.price_uzs is nullable; both create_order and create_priced_order were previously found callable by authenticated users. create_order can therefore bypass tariff pricing. This must be resolved in a reviewed forward migration after all callers (Flutter, admin, Telegram and internal RPCs) are mapped.
- Production tariffs was empty at the time of the read-only review.
- No payment status/transaction model or provider integration was found in the reviewed Production schema.
- The approved test project ehjrgbbswebiqfyuwbmm is active, but its public schema was empty and the baseline application schema had not yet been applied in the last read-only inspection. Migration-history reconciliation is still a blocker.
- The Click merchant's actual SHOP API test credentials/environment have not been supplied or verified. Do not assume placeholder IDs or a public sandbox are valid.

## 3. Proposed architecture

Flutter customer app
  -> authenticated Supabase Edge Function: payment-create
  -> database transaction: lock order, verify owner/status, read server tariff price,
     create pending payment attempt and immutable amount/currency snapshot
  -> provider adapter:
       Payme Merchant API adapter
       Click SHOP API adapter
  -> provider-hosted payment page / app handoff

Provider -> public provider-specific callback endpoint
  -> authenticate/signature validation
  -> validate merchant order reference, amount, currency, provider transaction ID
  -> idempotent database state transition
  -> payment event + audit record
  -> order payment state updated in the same DB transaction

Flutter polls/reads the user's own payment status through authenticated RLS-protected API.
Return URL/deep link is informational only and never marks an order paid.

Use separate endpoints or strictly separated handlers for Payme and Click. Do not mix their callback formats or signature algorithms.

## 4. Internal data model (proposal, not applied)

### payments
- id UUID primary key
- order_id UUID foreign key
- customer_id UUID
- provider constrained to payme | click
- provider_payment_id nullable
- merchant_reference unique, random and non-guessable
- amount_tiyin BIGINT (canonical integer minor unit)
- currency CHAR(3), initially UZS
- status: pending | processing | paid | cancelled | failed | refund_pending | refunded | partially_refunded
- expires_at, created_at, updated_at, paid_at, cancelled_at
- unique idempotency key for a customer/order/provider attempt

### payment_provider_transactions
- id UUID primary key
- payment_id UUID foreign key
- provider
- provider_transaction_id
- provider_prepare_id nullable (Click)
- provider_state
- amount_tiyin
- raw_payload_hash (not raw sensitive payload)
- received_at, processed_at
- unique(provider, provider_transaction_id)
- unique(provider, provider_prepare_id) where not null

### payment_events
- append-only event id, payment_id, event_type, actor/provider, timestamp
- sanitized metadata only; never card data, secrets, authorization headers or full callback credentials

All exposed tables: RLS enabled. Customer can read only their own payment summaries. Clients have no direct INSERT/UPDATE/DELETE rights. Provider state changes happen only through narrowly scoped server/database functions.

## 5. Amount and pricing rules

- Store money as integers; no floating-point arithmetic.
- Canonical internal unit: tiyin (amount_tiyin).
- The server obtains the order's final price from the tariff calculation and stores an immutable snapshot on the payment attempt.
- Flutter may send order ID and provider choice only; ignore any client-supplied amount, discount, currency or paid flag.
- Payme Business Merchant API documents amounts in tiyin.
- Click adapter must convert to the exact unit/format required by the contracted Click SHOP API. Verify this against the current official Click request specification and merchant account before implementation; add explicit conversion tests to prevent a 100x error.
- Reject zero/negative amounts, currency mismatch, changed order totals and attempts against cancelled/completed orders.

## 6. Provider protocol boundaries

### Payme
Use Payme Business Merchant API JSON-RPC for the Uzbekistan merchant integration, subject to the merchant's issued test cashbox credentials and current Payme documentation.
Implement and test:
- CheckPerformTransaction
- CreateTransaction
- PerformTransaction
- CancelTransaction
- CheckTransaction
- GetStatement

Validate merchant authorization before processing. Check order ownership/reference, amount in tiyin, order eligibility and transaction state. Repeated requests must return the same logical result and must not create a second payment or complete an order twice.

Do not confuse Payme Business Merchant API with the separate Payme hosted-checkout Payments API documentation or reuse credentials between products.

### Click
Use Click SHOP API's Prepare (action=0) and Complete (action=1) flow.
- Prepare validates signature, merchant/service identifiers, order reference, exact amount and order eligibility; create/return one stable prepare record.
- Complete validates signature and matching prepare record; finalize only once.
- Handle repeated Prepare/Complete idempotently and return the documented response/error codes.
- Verify the official Click test procedure, callback fields, amount representation and test credentials with Click before any provider sandbox call. If no provider sandbox is provisioned for the merchant, use local signed-request fixtures/mocks only; do not make real payments as a substitute.

## 7. Security requirements (release blockers)

1. Secrets:
   - Store test credentials only in the test project's Edge Function secrets.
   - Separate PAYME_TEST_* and CLICK_TEST_* names from any future production secret names.
   - Never commit credentials, place them in Flutter, SQL migrations, GitHub logs, chat or error telemetry.
   - Never reuse Supabase service/secret keys as provider credentials.
2. Environment isolation:
   - Hard-pin the test deployment to project ref ehjrgbbswebiqfyuwbmm.
   - Test configuration must reject live Payme/Click hosts and live credentials.
   - Production project gngzbkqmgmouelsvtjqo must not appear in test deployment configuration or CI secrets.
3. Authentication:
   - Payme: validate the exact merchant authentication mechanism and constant-time compare credentials.
   - Click: verify sign_string exactly as specified by Click, preserving original request field representations; reject stale timestamps/replays according to provider protocol.
   - Do not trust source IP allowlisting as the only authentication factor.
4. Idempotency and concurrency:
   - Unique provider transaction identifiers and unique merchant references.
   - Lock the payment/order row during state transitions.
   - Repeated callback returns a stable response; only one paid transition/event can exist.
   - Unknown transaction, wrong amount, wrong currency, wrong merchant, wrong order, stale/replayed request -> reject without changing order.
5. State machine:
   - Only verified provider confirmation can transition payment to paid.
   - A return URL, app foreground event, screenshot, client RPC or admin UI refresh cannot mark paid.
   - Never regress paid to pending/failed on a delayed callback.
   - Refunds require a separate provider-confirmed transition and an audited authorized action.
6. Data minimization:
   - Use hosted payment pages; Nazar Express does not receive or store PAN/CVV.
   - Redact credentials, card data, callback authorization and personal data from logs.
   - Keep sanitized payload hash and provider IDs for audit/reconciliation.
7. Order safety:
   - Payment success must not bypass order status, courier assignment, delivery-code or cancellation rules.
   - Payment status and corresponding order payment fields update atomically.
   - A cancelled order cannot receive a new payment attempt; race conditions must be covered by row locks and tests.

## 8. Test plan

Unit/contract tests:
- valid and invalid Payme authentication
- valid and invalid Click signature
- unknown order/reference
- wrong amount (including 100x conversion error), wrong currency and wrong merchant/service
- duplicate callback / duplicate provider transaction
- callback replay and stale timestamp
- concurrent Complete/PerformTransaction requests
- cancellation before and after confirmation
- delayed callback after cancellation or order status change
- provider timeout / unknown outcome without unsafe duplicate charge
- return URL opened manually does not mark paid
- no secrets or card details in logs
- customer A cannot read customer B's payment
- anonymous user cannot create/read/update payments
- Flutter cannot set amount/status/provider transaction ID
- order pricing cannot be bypassed through direct create_order RPC

Sandbox acceptance tests:
- Payme test sale, successful callback, decline, cancel, statement reconciliation and refund according to the test account's enabled features.
- Click Prepare/Complete success, bad signature, wrong amount, duplicate Prepare, duplicate Complete, cancellation and reconciliation using the merchant's confirmed test environment.
- Confirm all provider test transactions are test-only and no real funds move.

## 9. Safe implementation sequence

1. Finish migration-history reconciliation and establish the approved test project's baseline. Do not skip historical migrations or replay Production migrations blindly.
2. Verify test project ref/host and inspect schema; confirm this is the approved isolated project.
3. Resolve the price bypass design: map every caller of create_order/create_priced_order and ensure all customer order creation paths use server pricing. Do not revoke a function until callers are verified.
4. Add payment schema and narrow RPCs as a reviewed forward-only migration in test only.
5. Implement Payme and Click handlers with provider contract fixtures; add unit/SQL authorization tests.
6. Provision test-only credentials out of band after test merchant accounts are confirmed.
7. Deploy test Edge Functions only to ehjrgbbswebiqfyuwbmm and run sandbox acceptance tests.
8. Complete security review, Flutter integration tests and Android device tests.
9. Production readiness is a separate approval and release plan. This document does not authorize Production changes.

## 10. Official documentation references

- Payme Business Merchant API methods: https://developer.help.paycom.uz/metody-merchant-api/
- Payme Business CheckPerformTransaction: https://developer.help.paycom.uz/metody-merchant-api/checktransaction/
- Payme API reference (checkout API, separate integration product): https://docs.payme.uz/api/introduction/
- Click API overview: https://docs.click.uz/click-api/
- Click testing/flow overview: https://docs.click.uz/click-api-testing/
- Supabase Edge Function secrets: https://supabase.com/docs/guides/functions/secrets
