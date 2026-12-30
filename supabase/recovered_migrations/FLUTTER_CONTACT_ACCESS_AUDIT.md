# Flutter contact access audit

Date: 2026-12-31

## Finding

The Flutter source inspected on the current main branch still reads
`public.order_contacts` directly in at least two places:

1. Admin/order-list loading selects `order_id, sender_name, sender_phone,
   recipient_name, recipient_phone` from `order_contacts`.
2. Order detail loading selects sender and recipient names and phone numbers
   directly from `order_contacts`.

The inspected source does not call `get_order_contacts`.

A separate main-branch migration
`20261227170000_restrict_order_contact_phone_access.sql` defines
`get_order_contacts(uuid[])`, revokes direct table privileges from
`public`, `anon`, and `authenticated`, and grants the scoped RPC to
`authenticated`. It also removes participant SELECT policies.

## Impact

If that migration is applied while the Flutter code continues to use direct
table SELECT, the affected screens will no longer be able to load contact rows.
The UI may show blank contact information or an error depending on its error
handling. This is a client/server compatibility issue that must be resolved
before deploying the privacy migration.

This is distinct from the current Production state: the read-only Production
inspection found no table SELECT grant for API roles, and no
`get_order_contacts` function. Therefore the source code's direct queries
are already inconsistent with the inspected Production grants, although
actual user-facing behaviour should be confirmed with authenticated integration
tests rather than inferred from source alone.

## Required code change (not applied)

Before the privacy migration is deployed, replace direct reads with a call to
`get_order_contacts` using the relevant order IDs. Preserve the existing
role-based display behaviour and handle null phone values for users who are
not authorized to see them. Do not rely on broad direct table SELECT grants
as a workaround.

## Test requirements

- Customer sees contact names and phone numbers only for their own orders,
  subject to the intended product policy.
- Assigned courier sees permitted contact data for assigned orders.
- Operator/supervisor receives names but phone values are null if that is the
  chosen policy.
- Admin/super-admin sees phone numbers only if explicitly authorized.
- Unrelated users cannot retrieve contact rows.
- Anonymous role cannot execute the RPC.
- Batch requests above 100 IDs are rejected.
- UI handles null phone values without displaying literal `null`.

## Safety

This is a source audit and recommendation only. No Flutter source or database
was changed in this step.
