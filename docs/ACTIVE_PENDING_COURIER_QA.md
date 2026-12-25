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
4. Rejected courier cannot see or accept open orders, even if an old profile row has availability ON.
5. Rejected courier cannot turn availability ON through set_courier_availability; turning it OFF remains allowed.
6. Pending courier assigned to an order can move assigned -> picked_up -> in_transit -> completed.
7. A different courier cannot update the assigned order.
8. Two couriers racing to accept the same pending order: exactly one succeeds.
9. Approved + available courier behavior remains unchanged.
10. Admin manual assignment remains limited to approved couriers.
11. Customer and courier receive no raw phone numbers.
12. New-order notifications reach registered couriers, including inactive and pending couriers.
13. Completion works without requesting or entering a delivery code.
14. A soft-deleted order cannot be accepted or progressed by a courier.

Do not apply this migration to production until all staging tests pass.

15. A soft-deleted order cannot be cancelled by its customer.
16. A soft-deleted order cannot be assigned, cancelled, or failed through admin order management.
17. Dashboard live order totals exclude soft-deleted order history.
18. Only Super Admin can list, delete, or restore soft-deleted order history.
19. Authenticated customers/couriers cannot directly SELECT from order_contacts after the phone-privacy migration is applied.
20. get_order_contacts returns names but null phone fields to customers and assigned couriers.
21. get_order_contacts returns phone fields only to Admin/Super Admin, and never to operators or supervisors.
22. A user cannot use get_order_contacts to read another user's unrelated order contacts.
23. Anonymous users cannot execute any application RPC that requires authentication.
24. AI helper tables and delivery_codes remain inaccessible to anon/authenticated roles unless a narrowly scoped server-side workflow is introduced.

25. After migration, default privileges for new public tables and sequences do not grant access to PUBLIC, anon, or authenticated.
26. After migration, new public functions are not executable by PUBLIC, anon, or authenticated unless an explicit grant is added.
27. Existing app RPCs still work for their intended authenticated roles after the explicit grants are reviewed.
