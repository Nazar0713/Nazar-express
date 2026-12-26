# PR #18 — Phone privacy review and staging test plan

Scope: validate `get_order_contacts(uuid[])` and the Flutter callers introduced by PR #18.
Environment: isolated Supabase development branch only. Do not apply this migration to production.

## Static review findings

1. The RPC requires an authenticated user, caps requests at 100 order IDs, and returns rows only for orders owned by the caller, assigned to the caller, or visible to an admin/super-admin.
2. Raw phone fields are returned only when `has_staff_role(['super_admin','admin'])` is true.
3. Direct table privileges are revoked from `public`, `anon`, and `authenticated`; the former participant-read policy is dropped.
4. The Flutter order list and admin detail screens use the RPC rather than direct `order_contacts` SELECT.
5. **Role-coverage issue to verify:** the RPC's row filter grants staff-wide row visibility only to `admin` and `super_admin`. Existing admin functionality elsewhere recognizes `operator` and `supervisor`. Confirm whether those roles must see contact names (but not phone numbers). If yes, revise the RPC to distinguish (a) staff allowed to see names from (b) staff allowed to see raw phones before merge.

## Staging setup

- Create an isolated Supabase development branch from the current production schema.
- Confirm the branch project reference is different from production.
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
| Operator | Confirm expected staff-name access | Confirm | No unless policy explicitly allows | No |
| Supervisor | Confirm expected staff-name access | Confirm | No unless policy explicitly allows | No |
| Admin | Yes | Yes | Yes | Yes |
| Super admin | Yes | Yes | Yes | Yes |

For all allowed non-admin participant rows, assert both phone fields are SQL NULL. For all denied orders, assert no row is returned. Verify a user cannot increase access by passing multiple UUIDs, duplicate UUIDs, null arrays, or more than 100 IDs.

## Database checks

- Anonymous execution of the RPC is denied.
- Authenticated execution is allowed only after the row-level authorization filter.
- Direct SELECT on `public.order_contacts` fails for `anon` and `authenticated`.
- The existing order-creation RPC can still insert contact rows after direct table grants are revoked.
- Admin role lookup uses active staff memberships only.
- Deleted orders return no contacts.
- The RPC's function owner, EXECUTE grants, and SECURITY DEFINER search_path are reviewed.

## Flutter regression checks

- Order list renders sender and recipient names without phones for customer/courier accounts.
- Admin detail screen renders masked text when phone values are null.
- Admin/super-admin detail screen receives raw phones only where intended.
- Empty RPC result, network failure, and permission-denied responses do not crash the screen.
- No remaining client code directly selects `order_contacts`.

## Release gate

Do not merge PR #18 or apply its migration to production until:
1. Role expectations for operator/supervisor are decided and implemented.
2. All authorization and direct-table-access tests pass on the isolated branch.
3. Flutter analyzer and automated tests pass.
4. Android customer, courier, and admin flows are manually verified.
5. The migration is confirmed to preserve order creation and existing admin workflows.
