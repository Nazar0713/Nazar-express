# Production runtime comparison: delivery and contact privacy

Date: 2026-12-31

This is a read-only comparison of current Production metadata with three
checked-in SQL migrations on branch `test/security-pr18-phone-privacy`.
No database changes were made.

## Confirmed delivery-code mismatch

Production has these columns:

- `orders`: no `requires_delivery_code` column.
- `profiles`: no `requires_delivery_code` column.

Production function privileges:

| RPC | authenticated EXECUTE |
|---|---:|
| `request_delivery_confirmation(uuid)` | no |
| `confirm_delivery_code(uuid,text)` | no |
| `advance_delivery_status(uuid,order_status)` | yes |
| `create_order(...)` | yes |

Production does have `request_delivery_confirmation` and
`confirm_delivery_code` function definitions. They are not executable by
the authenticated role. The `complete_delivery_without_code(uuid)` function
is absent.

The Production `create_order` function does not read or snapshot a
`requires_delivery_code` preference. The Production
`advance_delivery_status` function maps `awaiting_confirmation` directly
to `completed` as a temporary no-code compatibility path.

The checked-in migrations
`20261226120000_require_delivery_code_for_completion.sql` and
`20261226130000_customer_delivery_code_preference.sql` implement a materially
different flow: four-digit code RPC grants, preference columns, a no-code
completion RPC, and prevention of direct courier completion through
`advance_delivery_status`.

**Assessment:** the current checked-in customer preference / four-digit delivery
confirmation flow is not deployed in Production. This is a confirmed
application/database incompatibility. Do not fix it by granting EXECUTE alone;
the missing columns and missing function require a reviewed, complete migration.

## Contact-phone privacy: policy exists, but table access is not granted

Production has an RLS policy on `order_contacts` allowing SELECT for a customer,
the assigned courier, or an admin. However, the read-only table privilege
inspection returned no table grants for `order_contacts` to API roles. Therefore
the policy alone does not establish that those users can read raw phone rows.

The branch migration
`20261225144500_hide_order_contact_phones_from_participants.sql` introduces
`get_order_contacts(uuid[])`, masks phone values for non-admin staff and
participants, drops the old participant SELECT policy, and revokes direct
table privileges from `public`, `anon`, and `authenticated`.

Production function inventory did not show `get_order_contacts`. This indicates
the branch's scoped contact RPC is not present in Production. It is not proof
of a live phone-data exposure because direct table grants were not found.

## Other observed behaviour

Production `admin_manage_order` checks that an assigned courier is approved.
Production `advance_delivery_status` also checks courier approval and
assignment. These controls are present in the inspected function definitions.

## Safe next steps

1. Treat the delivery-code mismatch as release-blocking until the complete
   migration chain is reconciled and tested against the empty test project.
2. Review the Flutter contact-reading path to confirm it uses the intended
   `get_order_contacts` RPC and does not rely on direct table SELECT.
3. Build a test-only migration sequence after comparing SQL bodies and
   dependencies. Do not replay all active or recovered files blindly.
4. Add authenticated-role integration tests for delivery RPC privileges,
   code/no-code paths, phone masking, RLS, and admin/courier authorization.
5. Only after passing tests, prepare a separate Production deployment plan
   for explicit approval.

## Safety boundary

No Production or test database was modified. Do not merge PR #33 or apply
migrations/grants to Production without explicit approval.
