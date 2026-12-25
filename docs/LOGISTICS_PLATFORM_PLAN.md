# Nazar Express — Logistics Marketplace Foundation

## Product direction
Nazar Express evolves from a courier MVP into a unified logistics marketplace for customers, cargo owners, drivers, couriers, logisticians and administrators. The existing Flutter application and Supabase project remain the foundation; do not replace the production app or database.

## Approved launch scope — Uzbekistan first

The first production launch is domestic-only: the 12 regions (viloyatlar), the Republic of Karakalpakstan, and Tashkent city as a separate top-level service area. International freight is deferred to a later phase. Keep the data model country-aware so international locations can be added later without changing domestic order IDs or route relationships.

Add the 14 top-level service areas from the authenticated Admin catalog screen's idempotent setup action. District/city coverage must be added from a verified administrative dataset before claiming full nationwide city-level coverage. Do not invent tariff prices; administrators will configure approved tariffs after the business pricing model is confirmed.

## Verified live-backend baseline — 2026-12-25

- `service_regions`, `service_cities` and `tariffs` currently contain no rows; RLS is enabled. Do not claim city-level nationwide coverage until a verified district/city catalogue is loaded.
- Region and city catalog writes are audited and require an authenticated administrator context. The mobile Admin catalog screen now includes an idempotent "load Uzbekistan regions" action; it inserts missing entries only and leaves existing rows untouched. Do not bypass the audit trigger with a service-role SQL insert.
- The live `create_order` function had drifted back to an eight-character alphanumeric delivery code, while the courier confirmation validator still expected eight characters even though the separate request function generated four digits. Both ends are now aligned: four-digit numeric codes are generated from cryptographically secure random bytes, only hashes are stored, the existing expiry and five-attempt limit remain, and anonymous execution is denied. Applied migrations: `20261225143650_restore_four_digit_delivery_code` and `20261225143838_align_four_digit_confirmation_validation`. A 1,000-sample format check returned 1,000 valid four-digit numeric codes.

## Temporary delivery-code disable — 2026-12-25

Courier confirmation codes are temporarily disabled in the live Supabase project. New customer orders no longer generate or return a receiver code; the request/confirm RPCs are revoked from authenticated and anonymous clients. An assigned, approved courier can complete an in-transit order directly. The server still checks authentication, approved courier status and order assignment, and records the completion event and customer notification. A compatibility mapping lets older app builds that request `awaiting_confirmation` complete the order directly. The Flutter branch removes the code prompt and code display. This is a temporary operational mode; restore code generation and confirmation only after the full end-to-end flow is retested.

## Reference analysis
The supplied Universal Logist screenshots demonstrate useful patterns:
- Vehicle-class filters (small, medium, heavy truck).
- Origin/destination filters and optional unknown-location listings.
- Weight range filters with kg/ton units.
- Keyword include/exclude filters and blocked phone numbers.
- Preview/testing of a filter against a sample cargo listing.
- Separate user roles for cargo owner, logistics operator and driver.
- Subscription plans, payment instructions and manual receipt review.
- Dashboard counters and pause/resume controls.

These are design references, not requirements to copy verbatim. Competitor prices, payment-card details, wording and branding must not be copied.

## Product modules

### 1. Accounts and roles
- Customer / sender
- Cargo owner
- Driver / carrier
- Logistician / dispatcher
- Courier
- Administrator and super administrator

Use server-enforced role and permission checks. A user may have customer and courier modes under one account. Admin access remains separate from the courier interface.

### 2. Cargo marketplace
A cargo listing should support:
- Cargo title, category, description and photos.
- Origin and destination as structured country/region/city/place fields.
- Pickup and delivery windows.
- Weight (kg or tonnes), dimensions and volume.
- Required vehicle class and optional body/equipment (tent, refrigerated, trailer, etc.).
- Offered price or negotiable flag, currency and payment terms.
- Contact visibility rules and listing expiry.
- Listing status, moderation status and audit history.

### 3. Vehicle and courier catalogue
- Last-mile: walking, bicycle, scooter, motorcycle, car.
- Small: Labo, Damas, Kia, Porter, Gazel.
- Medium: Isuzu, Kamaz, FAW.
- Heavy: truck, tent, refrigerated vehicle, trailer and low-loader.
- Store actual payload capacity, dimensions, body type, equipment and service area. Vehicle names alone must not determine capacity.

### 4. Search and matching
- Filter by origin, destination, radius, date, weight, volume, vehicle class, cargo category and price.
- Include/exclude keywords and optional blocked contacts.
- Explicitly label listings with missing route or weight data.
- Preview a filter against a sample listing before saving it.
- Match using hard constraints first (capacity, vehicle equipment, route and dates), then rank by distance, price, reliability and availability.
- Explain why a listing matched. Do not silently hide uncertain matches.

### 5. Orders and delivery
- Cargo listing -> offer/quote -> accepted assignment -> pickup -> in transit -> delivered -> recipient confirmation -> completed.
- Atomic assignment prevents two drivers taking the same order.
- Use expiring, rate-limited delivery confirmation codes; never store raw codes.
- Cancellation and dispute flows require reason, permission checks and audit events.

### 6. Subscription and payments
- Configurable plans, trial period, start/end dates, grace period and feature limits.
- Server-side entitlement checks; client UI is not authoritative.
- Payment provider integration should be preferred over exposing personal card details.
- If manual transfer is temporarily used, store receipt privately, require admin review, record reviewer and decision, and prevent duplicate activation.
- Prices, currencies, tax and refund rules require explicit business approval; do not copy Universal Logist prices.

### 7. Telegram Mini App
- Telegram bot opens a responsive Mini App.
- Verify Telegram init data on the server; never trust client-supplied user IDs.
- Reuse Supabase business data and authorization rules with the Flutter app.
- Share deep links to cargo listings and order status.
- Keep secrets and privileged actions server-side.

### 8. AI operations team
Seven OpenAI-powered helpers coordinated by a central orchestrator:
1. Order AI — validates and monitors orders.
2. Courier AI — recommends eligible couriers/drivers.
3. GPS AI — summarizes route and delivery progress.
4. Security AI — flags suspicious activity.
5. Customer AI — answers customer questions.
6. Analytics AI — produces operational reports.
7. Logistics AI — matches cargo, vehicles and routes.

AI helpers communicate through durable task/event records and validated tool calls. Each task records requester, assignee, input, output, status, timestamps and trace ID. AI cannot independently cancel orders, alter payments, approve subscriptions or change permissions; those actions require authorized human confirmation.

## Suggested data domains
- profiles, user_roles, staff_permissions
- service_regions, locations
- vehicles, vehicle_capabilities, driver_availability
- cargo_listings, cargo_photos, cargo_offers
- orders, order_assignments, order_status_events
- saved_filters, blocked_contacts
- subscription_plans, subscriptions, payment_receipts, payment_reviews
- notifications, disputes, audit_logs
- ai_agents, ai_tasks, ai_task_events

Use UUID primary keys, UTC timestamps, explicit status enums/check constraints, foreign keys, indexes for search, and Row Level Security on every user-facing table. Use private storage buckets for identity and payment evidence.

## Delivery roadmap

### Phase 0 — Baseline and safety
- Verify current Flutter analyzer/tests and latest APK workflow.
- Review existing Supabase schema, RLS policies, RPCs and indexes.
- Check role boundaries, contact privacy, delivery-code handling and admin audit trail.
- Preserve the existing release signing key and avoid destructive database changes.

### Phase 1 — Logistics foundation
- Normalize regions, cities, cargo and vehicle catalogues.
- Add cargo listing and driver/vehicle capability models.
- Build validated cargo creation and structured route selection.
- Add server-side search filters and saved filters.

### Phase 2 — Marketplace operations
- Offers, assignments, dispatch dashboard and order lifecycle.
- Matching engine with explainable results.
- Admin moderation, disputes and audit history.

### Phase 3 — Monetization
- Subscription entitlements and admin-managed plans.
- Secure payment provider or controlled receipt-review workflow.
- Billing history, expiry reminders and renewal handling.

### Phase 4 — Telegram Mini App
- Bot entry point, server-verified Telegram identity and responsive web UI.
- Shared backend and role permissions with Flutter.

### Phase 5 — Maps and AI
- Select map provider and configure keys securely.
- Geocoding, route estimates and opt-in live tracking.
- Seven-agent orchestration with human approval gates.

### Phase 6 — Release readiness
- Unit, integration, RLS and end-to-end tests.
- Android device testing, accessibility and localization.
- Monitoring, backups, incident response and staged rollout.

## Non-negotiable quality gates
- No secrets in source code or client bundles.
- No trusting client-side role, price, payment or subscription state.
- Every privileged operation is authorized server-side and audited.
- No live GPS tracking without explicit consent and clear visibility.
- No release claim based only on successful APK compilation; test real user journeys.
- Use additive migrations and backups; never drop production data as part of feature work.

## Open business decisions
- Supported currencies and final tariff model.
- Whether cargo listings are public, subscription-only or mixed.
- Payment provider and refund/dispute policy.
- Driver verification requirements and permitted vehicle classes.
