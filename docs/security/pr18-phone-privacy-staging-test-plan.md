# PR #18 — Phone privacy review and staging test plan

Scope: validate `get_order_contacts(uuid[])` and the Flutter callers introduced by PR #18.
Environment: GitHub test branch only until an isolated Supabase staging environment is approved. Do not apply this migration to production.

## Agreed access policy

- Customer: sees names for their own orders; sender/recipient phone numbers are hidden.
- Assigned courier: sees names for orders assigned to them; sender/recipient phone numbers are hidden.
- Unassigned courier: cannot read unrelated order contacts.
- Operator and supervisor: can see names for all non-deleted orders; phone numbers are hidden.
- Admin and super-admin: can see names and phone numbers for all non-deleted orders.
- Anonymous users: cannot execute the RPC.

## Static review findings

1. The RPC requires an authenticated user and caps requests at 100 order IDs.
2. `has_staff_role(['super_admin','admin','operator','supervisor'])` controls staff-wide name access. A separate `has_staff_role(['super_admin','admin'])` check controls phone visibility. Both checks are based on active memberships in `admin_memberships`.
3. Non-staff customers and couriers receive contact rows only for their own or assigned orders; both phone fields are SQL NULL.
4. Direct table privileges are revoked from `public`, `anon`, and `authenticated`; the former participant-read policy is dropped.
5. The Flutter order list and admin detail screens use the RPC rather than direct `order_contacts` SELECT.

## Staging setup

- No Supabase staging branch has been created: the quoted staging cost was declined.
- Before database tests, obtain approval for an isolated Supabase development branch and confirm its project reference differs from production.
- Apply migrations on that branch only.
- Use synthetic users, orders, and phone numbers; never copy real customer contact data.
- Keep service-role credentials out of Flutter, GitHub logs, test output, and this document.

## Authorization test matrix

| Actor | Own order | Assigned order | Unrelated order | Raw phone visible? |
|---|---:|---:|---:|---:|
| Anonymous | Denied | Denied | Denied | No |
| Customer | Yes | No | No | No |
| Assigned courier | Yes | Yes | No | No |
| Unassigned courier | No | No | No | No |
| Operator | Yes | Yes | Yes | No |
| Supervisor | Yes | Yes | Yes | No |
| Admin | Yes | Yes | Yes | Yes |
| Super admin | Yes | Yes | Yes | Yes |

For customers and assigned couriers, assert both phone fields are SQL NULL. For denied orders, assert no row is returned. Verify a user cannot increase access by passing multiple UUIDs, duplicate UUIDs, null arrays, or more than 100 IDs. Verify inactive staff memberships do not grant staff-wide access.

## Database checks

- Anonymous execution of the RPC is denied.
- Authenticated execution is limited by the role and order filters above.
- Direct SELECT on `public.order_contacts` fails for `anon` and `authenticated`.
- The existing order-creation RPC can still insert contact rows after direct table grants are revoked.
- Staff role lookup uses active staff memberships only.
- Deleted orders return no contacts.
- The RPC's function owner, EXECUTE grants, and SECURITY DEFINER search_path are reviewed.

## Delivery confirmation security finding

The production database review found that the current `advance_delivery_status` implementation can move an order directly to `completed` when the caller sends `awaiting_confirmation`. This bypasses the intended recipient-code check.

A test-branch migration, `20261226120000_require_delivery_code_for_completion.sql`, now restricts `advance_delivery_status` to the `picked_up` and `in_transit` transitions only. It also defines the 4-digit `request_delivery_confirmation` and `confirm_delivery_code` RPCs and grants execution to `authenticated` only. The courier app calls the request RPC to send the code to the customer, then the confirm RPC to complete the order. The production database has not been changed.

Additional staging tests:
- Calling `advance_delivery_status` with `awaiting_confirmation` or `completed` is rejected.
- Only the assigned, approved courier can request delivery confirmation.
- The valid 4-digit code completes the order exactly once.
- Invalid codes increment the attempt counter; after five attempts, further attempts are rejected.
- Re-requesting a code while an unconsumed code is active is rejected, so a courier cannot reset the five-attempt guessing limit by repeatedly requesting new codes.
- After code expiry, a new code may be issued; verify that old codes remain unusable.
- Expired and already-consumed codes cannot complete an order.
- A courier cannot complete an order by calling any status-update RPC without the recipient code.

## Flutter regression checks

- Customer/courier order screens show names but not phone numbers.
- Operator/supervisor screens show names for all orders and hide both phone numbers; admin/super-admin screens show names and phone numbers.
- Admin detail screen handles null phone values without crashing.
- Empty RPC result, network failure, and permission-denied responses do not crash the screen.
- No remaining client code directly selects `order_contacts`.

## Migration history reconciliation finding

A read-only comparison on 2026-12-26 found 58 migration versions recorded in the Production Supabase migration history, while the current test branch contains 42 migration files. 27 recorded version identifiers do not have an exact filename-prefix match in the current repository tree.

This does not prove that the SQL is missing: some migrations may have been renamed, consolidated, or removed after application. Do not re-run, rename, delete, or mark migrations as applied to reconcile this automatically. Before creating a fresh environment or applying further migrations, recover the original migration contents from Git history/deployment records and build a reviewed version-to-file mapping. Production migration history must remain unchanged during this investigation.

## Delivery-code hash strength finding (read-only review, 2026-12-26)

Production and the current test-branch migration hash the four-digit delivery code with plain SHA-256. A four-digit numeric code has only 10,000 possibilities; if an attacker obtains a database copy containing `delivery_codes.code_hash`, offline guessing is feasible even though the code is not stored in plaintext in that table.

A per-row salt alone does not solve the small search space. The stronger design is a keyed HMAC with a dedicated high-entropy secret stored in Supabase Vault (or another server-only secret store), never in the app, SQL migration, or repository. Do not reuse the existing Telegram secrets. No dedicated delivery-code secret currently exists in Vault, so this improvement is documented but not implemented. Provisioning a secret and changing the hashing functions require a separate controlled test plan and real database execution tests.

## Production-to-repository migration reconciliation (read-only, 2026-12-26)

- Production migration history: 58 entries.
- Test branch migration directory: 42 SQL files.
- Exact version-prefix matches: 31.
- Production versions without an exact matching filename prefix: 27.
- A manual name/content review found likely re-versioned counterparts for several entries (including notification update restrictions, temporary delivery-code disablement, customer order creation hardening, direct-insert restrictions, profile phone validation, and order-history changes). These are candidates, not a verified one-to-one history reconstruction.
- The Production history also contains six Telegram-related migration entries and an AI-team migration entry for which no corresponding SQL file is currently present in this branch's migration directory.
- Some delivery-code migration steps also appear to have been consolidated or re-applied under later versions. The current schema alone cannot prove the original migration source or ordering.

Do not fabricate replacement historical files or run old migrations again. The safe next step is to recover original SQL from Git commit history, deployment logs, or a trusted backup, then review a version-to-file mapping and verify it on an isolated database before any deployment.

## Additional Production delivery RPC finding

The current Production definitions confirm:
- `advance_delivery_status` still accepts the legacy `awaiting_confirmation` value and rewrites it to `completed`, allowing completion without the recipient code.
- `request_delivery_confirmation(uuid)` and `confirm_delivery_code(uuid,text)` both exist but currently do not grant EXECUTE to `authenticated` or `anon`. The current authenticated mobile client therefore cannot call these RPCs successfully.
- The test-branch migration restores authenticated-only execution for the two code RPCs and restricts direct status advancement. This has not been applied to Production.

## Release gate

Do not merge PR #18 or apply its migration to production until:
1. The agreed role policy is implemented and independently reviewed.
2. All authorization and direct-table-access tests pass on an isolated Supabase branch.
3. Flutter analyzer and automated tests pass.
4. Android customer, courier, operator, supervisor, and admin flows are manually verified.
5. The migration is confirmed to preserve order creation and existing admin workflows.


## Customer-controlled delivery confirmation preference (test-branch change, 2026-12-26)

- The 4-digit recipient confirmation option is OFF by default for new profiles.
- Customers can turn it on or off from the Profile screen; the preference is saved server-side.
- The order-creation RPC reads the saved preference and snapshots it into `orders.requires_delivery_code`. Changing the profile preference later affects only new orders, not existing ones.
- The legacy 8-character code is no longer generated or displayed at order creation. When confirmation is enabled, the assigned approved courier requests a fresh 4-digit code after the order is in transit; the code is sent to the customer's own notification.
- When confirmation is disabled for an order, only the assigned approved courier can complete it through `complete_delivery_without_code`, and only from `in_transit`. The generic status RPC cannot bypass either path.
- Existing non-terminal orders with legacy delivery-code rows are migrated to require confirmation; their old active codes are cleared so a fresh 4-digit code can be issued when the courier reaches the delivery step.

Additional tests still required on an isolated Supabase database:
- New profile preference defaults to false.
- A customer can enable and disable only their own preference; anonymous callers and staff/admin accounts are denied.
- Order creation snapshots true/false correctly and never returns a plaintext delivery code.
- Changing the profile setting after order creation does not change the stored order setting.
- Enabled orders reject code-free completion and accept only a valid, unexpired 4-digit code.
- Disabled orders reject code requests and code confirmation, and allow only the assigned approved courier to complete from `in_transit`.
- A courier cannot complete another courier's order, complete a deleted order, or use generic status advancement to bypass either policy.

No Supabase staging database is available. The migration and Flutter changes have only been checked by GitHub CI so far; no database migration has been applied and no Android device test has been completed.
