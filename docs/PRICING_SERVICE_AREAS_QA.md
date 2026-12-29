# Phase 5 — Pricing and Service Areas QA

## Scope

- The initial pickup point is Qarshi, Qashqadaryo.
- The destination selector contains the 14 top-level service areas of Uzbekistan.
- Destination city/district and street details are entered in the destination address field.
- A route is bookable only when an administrator has created and activated a tariff for the Qarshi-origin city and destination region.
- No tariff amounts are seeded by this migration. Business prices must be entered and approved by the operator.

## Price calculation

`price_uzs = base_price_uzs + extra_kg_price_uzs × ceil(max(weight_grams - included_weight_grams, 0) / 1000)`

- Weight is required and must be 1–100000 grams.
- Any started kilogram above the included weight is charged as one full additional kilogram.
- The customer app requests a quote from the database.
- The create-order RPC calculates the price again on the server and stores both the tariff reference and the price snapshot on the order. The client cannot submit or override the final price.

## QA checklist

1. Confirm all 14 top-level areas appear in the customer destination selector.
2. Confirm Qarshi is the initial pickup city and the pickup region is Qashqadaryo.
3. Confirm a customer cannot create an order when no active tariff exists for the selected route.
4. Add one inactive tariff as an administrator; confirm it is not used for quotes.
5. Activate that tariff; confirm a quote is returned for the matching route.
6. Confirm a different destination region does not reuse that tariff.
7. Test a weight below the included weight, exactly at the included weight, 1 gram above it, and multiple kilograms above it.
8. Confirm each started additional kilogram is charged once, using integer arithmetic.
9. Confirm the create-order RPC rejects missing/invalid route IDs and invalid weights.
10. Confirm the final order stores `pickup_region_id`, `pickup_city_id`, `destination_region_id`, `tariff_id`, and the server-calculated `price_uzs`.
11. Confirm an ordinary customer cannot insert, update, activate, or delete tariffs directly.
12. Confirm only authorized catalog administrators can manage service areas and tariffs.
13. Confirm existing historical orders remain unchanged; their missing route IDs/prices are not fabricated.
14. Confirm the customer confirmation screen shows the tracking number and calculated price, not a delivery confirmation code.

## Operational note

The database schema and application code must be deployed together. Until the migration is applied and approved route tariffs are configured, customer order creation for these routes will be blocked with a clear missing-tariff error. No production migration is applied by this QA document.

## Migration dependency

Apply this migration only after the security and administrator migrations from PR #18, PR #19, and PR #21 have been merged in the documented order. Do not execute it against production before those prerequisites.
