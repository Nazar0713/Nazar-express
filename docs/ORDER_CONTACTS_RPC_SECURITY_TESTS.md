# Order contacts RPC security acceptance tests

Migration: `20261231180000_get_order_contacts_rpc.sql`

## Intended access rule

`public.get_order_contacts(uuid[])` returns a contact row only when the caller is:
- the order's `customer_id`;
- the order's currently assigned `courier_id`; or
- an active staff member in `super_admin`, `admin`, `operator`, or `supervisor`.

**Field-level privacy:**
- Customers and assigned couriers receive sender/recipient names, but both phone fields must be `NULL`.
- Active operators and supervisors receive names only; phone fields must be `NULL`.
- Active admins and super admins receive names and phone numbers.
- Inactive staff and unrelated users receive no rows.
- Soft-deleted orders are excluded for every role.

The function requires authentication and accepts at most 100 order IDs per call. Direct API access to `public.order_contacts` is revoked for `PUBLIC`, `anon`, and `authenticated`; clients must use the RPC.

## Required role matrix in isolated staging

| Caller | Own/customer order | Assigned courier order | Unrelated order | Soft-deleted order | Phone fields |
|---|---:|---:|---:|---:|---|
| Customer who created order | Allow | N/A | Deny | Deny | NULL |
| Assigned courier | Allow only if also customer | Allow | Deny | Deny | NULL |
| Unassigned courier | Deny | Deny | Deny | Deny | N/A |
| Active operator/supervisor | Allow | Allow | Allow | Deny | NULL |
| Active admin/super-admin | Allow | Allow | Allow | Deny | Visible |
| Inactive staff membership | Deny | Deny | Deny | Deny | N/A |
| Authenticated unrelated user | Deny | Deny | Deny | Deny | N/A |
| `anon` / unauthenticated caller | Deny | Deny | Deny | Deny | N/A |

## Input and regression checks

1. Empty UUID array returns zero rows.
2. Null array returns zero rows.
3. More than 100 IDs is rejected.
4. Duplicate IDs do not duplicate contact rows.
5. Unknown IDs and orders without an `order_contacts` row return no row.
6. Mixed batches return only rows individually authorized for the caller.
7. Assert customer/courier/operator/supervisor phone fields are NULL, including when a batch includes several orders.
8. Assert admin/super-admin phone fields are present for authorized orders only.
9. Assert direct SELECT on `public.order_contacts` fails for `anon` and `authenticated`.
10. Assert RPC EXECUTE is granted to `authenticated`, not `PUBLIC` or `anon`.
11. Verify customer/courier order list and admin detail screens render NULL phone fields safely.
12. Verify no remaining Flutter code directly selects from `order_contacts`.
13. Verify service-role backend and Telegram workflows still operate as intended.

## Validation limits

The SQL parser workflow validates syntax only. Runtime authorization, SECURITY DEFINER ownership, RLS interaction, direct-table denial and app integration must be tested on a restored isolated staging database. Do not apply this migration to Production as part of the Draft PR.
