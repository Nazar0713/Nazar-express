# Transport matching — staging validation plan

## Scope

This change adds structured transport categories for couriers and orders:
- `walking`
- `scooter`
- `small`
- `medium`
- `truck`

The customer order RPC records `required_vehicle_type` and the unknown-vehicle preference. A courier with a known transport category must match a specified order category; a courier with no saved category is governed by the order's `allow_unknown_vehicle` preference. The server-side `accept_order(uuid)` RPC checks approval, availability, and category compatibility while holding the order row lock.

## Compatibility and limits

- `allow_unknown_vehicle` means a courier whose `courier_vehicle_type` is not set may accept the order. The preference is checked by the server, including for newly created typed orders.
- A courier with a known category must match `required_vehicle_type` when the order specifies one. When the order category is NULL, any known courier category is eligible; an unknown-category courier still requires `allow_unknown_vehicle = true`.
- The existing `create_order` function remains the source of customer/profile validation, contact creation, tracking code and delivery code generation. The new wrapper calls it, then adds structured transport fields.
- Existing database weight limit remains 100,000 grams (100 kg). Pedestrian and scooter caps are additionally checked server-side at 20 kg and 50 kg.
- Medium/Fura loads above 100 kg remain unsupported until a separately reviewed weight-contract migration is prepared.
- The client-side filter is only a display convenience; acceptance compatibility is enforced by the database RPC.

## Required staging tests

Use a restored, dedicated staging database only. Do not apply this migration to Production.

1. Unauthenticated caller cannot set courier vehicle or create an order through the wrapper.
2. Non-courier cannot set `courier_vehicle_type`.
3. Invalid vehicle values are rejected.
4. A courier can save each of the five valid transport categories.
5. Customer order with each category stores the matching structured value.
6. Walking order over 20 kg is rejected by the server.
7. Scooter order over 50 kg is rejected by the server.
8. Order above the existing 100 kg limit is rejected.
9. Approved, available courier with matching category can accept, including a customer account with `courier_enabled = true` and role still set to customer.
10. Approved, available courier with a different category is rejected.
11. Unapproved or unavailable courier is rejected, even when category matches.
12. A registered dual-role customer/courier is not incorrectly rejected just because `profiles.role` remains `customer`.
13. An ordinary customer without `courier_enabled` cannot accept orders.
14. Two couriers racing to accept one order cannot both succeed.
15. A courier with no saved transport is rejected when `allow_unknown_vehicle = false`, and can accept when it is true.
16. A known courier with a different category is rejected even when `allow_unknown_vehicle = true`.
17. A known courier can accept an order whose `required_vehicle_type` is NULL.
18. Customer, courier and admin RLS visibility remains unchanged.
19. Delivery status, contact privacy, notifications and event creation still work after acceptance.


## Rollout gates

- SQL parser passes.
- Restore/replay succeeds on staging baseline.
- Role-based and concurrency tests pass.
- Flutter analyze and widget tests pass.
- Android debug APK builds from the exact current commit.
- Physical-device smoke test passes.
- PR remains Draft until all gates pass.

No Production migration or database write is included in this branch.
