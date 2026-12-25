# Active pending courier acceptance — QA plan

## Product rule
- Any registered courier whose availability is ON and whose review is pending or approved can see and accept an open order.
- Rejected couriers cannot accept or progress orders.
- An assigned pending courier can progress that order through pickup, transit and completion; availability may be switched off after accepting without blocking delivery progress.
- Admin/manual assignment remains restricted to approved couriers.
- Customer and courier phone numbers remain protected by the separate contact-access RPC migration.
- New-order notifications continue to be sent to all registered couriers, regardless of availability or review status.
- Delivery completion does not require a confirmation code.

## Required staging tests
1. Pending + available courier can see an open order.
2. Pending + available courier can accept the order.
3. Pending + unavailable courier cannot accept.
4. Rejected courier cannot accept, even if an old profile row has availability ON.
5. Pending courier assigned to an order can move assigned -> picked_up -> in_transit -> completed.
6. A different courier cannot update the assigned order.
7. Two couriers racing to accept the same pending order: exactly one succeeds.
8. Approved + available courier behavior remains unchanged.
9. Admin manual assignment remains limited to approved couriers.
10. Customer and courier receive no raw phone numbers.
11. New-order notifications reach registered couriers, including inactive and pending couriers.
12. Completion works without requesting or entering a delivery code.

Do not apply this migration to production until all staging tests pass.
