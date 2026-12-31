# Delivery code redelivery regression checks

These checks must be run against a restored, isolated staging schema before PR #53 can be considered for merge. No Production data should be copied.

## Required scenarios

1. **First delivery attempt**
   - Start with an order in `in_transit` and no row in `delivery_codes`.
   - Request confirmation.
   - Expect exactly one active code row and order status `awaiting_confirmation`.

2. **Successful confirmation**
   - Confirm with the correct, unexpired four-digit code as the assigned approved courier.
   - Expect the code row to have `consumed_at IS NOT NULL` and the order to become `completed`.

3. **Redelivery invalidates prior code**
   - Move a completed order back to `in_transit` using the supported administrative/reopen flow.
   - Expect all prior `delivery_codes` rows for that order to be deleted by the status trigger.
   - Request a new confirmation.
   - Expect a newly generated code row; the prior code must not validate.

4. **No-code completion after redelivery**
   - With customer preference enabled, attempt to set the order to `completed` without confirming the newly generated code.
   - Expect the database trigger to reject the update.

5. **Customer opted out**
   - With customer preference disabled, request confirmation while the order is `in_transit`.
   - Expect completion without a code, and a customer notification without a code value.

6. **Replay and expiry**
   - Reuse a consumed code, use an expired code, and use a wrong code until the attempt limit.
   - Each must fail without completing the order.

7. **Authorization**
   - A different courier, an unapproved courier, and an unauthenticated caller must not request or confirm the code.
   - Only the assigned approved courier may execute these operations.

## Scope and limitation

The migration added in this branch clears stale rows when the order transitions into `in_transit`. SQL parser CI checks syntax only; it does not execute these scenarios. These are staging acceptance tests, not claims that runtime validation has passed.
