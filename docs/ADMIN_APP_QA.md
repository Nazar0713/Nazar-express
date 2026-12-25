# Nazar Express Administrator App — QA Checklist

## Access and sign-in
- [ ] Signed-out user sees the administrator sign-in screen with the correct app title.
- [ ] Customer account without an active `admin_memberships` row is denied.
- [ ] Courier account without an active `admin_memberships` row is denied.
- [ ] Inactive staff membership is denied.
- [ ] Active `super_admin`, `admin`, `operator`, and `supervisor` memberships are recognized by server role, not by a client-supplied profile role.
- [ ] Sign-out returns to the administrator sign-in screen.
- [ ] Password reset works for an existing authorized staff account.

## Orders
- [ ] Staff can search by tracking code, pickup/destination address, and parcel description.
- [ ] Staff can filter orders by status and load further pages.
- [ ] Authorized staff can inspect order details and status history.
- [ ] Only Super Admin/Admin/Operator can assign or reassign a courier.
- [ ] Only Super Admin/Admin can cancel or mark an order failed.
- [ ] Only Super Admin can soft-delete order history and restore deleted orders.
- [ ] Deleted orders do not appear in active order lists or dashboard counts.
- [ ] Customer/courier phone numbers are withheld by the scoped contact RPC; authorized admin staff can view them.

## Courier management
- [ ] Admin/Super Admin can approve a pending courier.
- [ ] Admin/Super Admin can reject/block a courier.
- [ ] Admin/Super Admin can return a courier to pending review.
- [ ] Admin/Super Admin can toggle courier availability.
- [ ] Rejected couriers cannot turn availability on or accept orders.
- [ ] Operator/Supervisor can view courier information but cannot change review or availability.

## Staff management
- [ ] Only Super Admin can add or edit staff memberships.
- [ ] Only existing users can be assigned a staff role.
- [ ] Allowed assignable roles are Admin, Operator, and Supervisor.
- [ ] Super Admin cannot be changed or deactivated through the staff editor.
- [ ] Deactivated staff lose access immediately on the next authorization check.
- [ ] Staff changes create audit records.

## Service catalogue
- [ ] Admin/Super Admin can add and edit service regions.
- [ ] Admin/Super Admin can add and edit cities and link each city to a region.
- [ ] Admin/Super Admin can add and edit tariffs and toggle active state.
- [ ] Operator/Supervisor and ordinary users cannot change catalogue records.
- [ ] Catalogue writes create audit records.
- [ ] Inactive regions/cities/tariffs are not offered as active choices to customers.

## Dashboard and reporting
- [ ] Counts exclude soft-deleted orders.
- [ ] Completed-order value, today's completed-order value, and month's completed-order value are returned by the secured dashboard RPC.
- [ ] These amounts are labelled as the sum of completed order prices, not as confirmed cash receipts.
- [ ] Report totals are calculated server-side across all matching orders, not from the currently loaded page.

## Build and release
- [ ] Flutter analyzer passes.
- [ ] Flutter automated tests pass.
- [ ] Android debug APK builds in CI.
- [ ] Separate release administrator APK builds with its own application ID and app label.
- [ ] Install/update test on an Android device confirms the administrator app remains separate from the customer/courier app.
- [ ] No production migration is applied until the dependent PRs are merged in timestamp order and the final production migration is explicitly approved.
