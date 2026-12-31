# Order contacts RPC security acceptance tests

Migration: `20261231180000_get_order_contacts_rpc.sql`

## Intended access rule

`public.get_order_contacts(uuid[])` returns a contact row only when the caller is:
- the order's `customer_id`;
- the order's currently assigned `courier_id`; or
- an active staff member recognized by `public.is_admin()`.

Soft-deleted orders are excluded. The function requires authentication and accepts no more than 100 order IDs per call. It does not grant direct table access or expose contacts for unrelated orders.

## Required role matrix in isolated staging

| Caller | Own/customer order | Assigned courier order | Unrelated order | Soft-deleted order |
|---|---:|---:|---:|---:|
| Customer who created order | Allow | N/A | Deny | Deny |
| Assigned courier | Allow only if also customer | Allow | Deny | Deny |
| Unassigned courier | Deny | Deny | Deny | Deny |
| Active admin/operator/supervisor/super-admin | Allow | Allow | Allow | Deny |
| Inactive admin membership | Deny | Deny | Deny | Deny |
| Authenticated unrelated user | Deny | Deny | Deny | Deny |
| `anon` | Deny | Deny | Deny | Deny |
| Unauthenticated caller | Deny | Deny | Deny | Deny |

## Input and regression checks

1. Empty UUID array returns zero rows.
2. Null array raises a controlled error.
3. More than 100 IDs is rejected.
4. Duplicate IDs do not duplicate contact rows.
5. Unknown IDs and orders without an `order_contacts` row return no row.
6. Mixed batches return only rows individually authorized for the caller.
7. Existing app customer/courier order list and admin detail screens display the correct contact data.
8. Confirm direct table access remains governed by the existing RLS policy; this RPC must not broaden it.
9. Confirm function EXECUTE is granted to `authenticated` only, not `PUBLIC` or `anon`.

## Validation limits

The SQL parser workflow validates syntax only. Runtime authorization, SECURITY DEFINER ownership, RLS interaction and app integration must be tested on a restored isolated staging database. Do not apply this migration to Production as part of the Draft PR.
