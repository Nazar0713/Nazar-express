# Super Admin contact phone visibility — staging checks

## Expected access matrix

| Actor | Sender/recipient names | Phone numbers | Can change visibility |
|---|---:|---:|---:|
| Super Admin | Yes | Yes | Yes |
| Active admin explicitly allowed by Super Admin | Yes | Yes | No |
| Active admin not allowed | Yes | No | No |
| Active operator/supervisor explicitly allowed | Yes | Yes | No |
| Active operator/supervisor not allowed | Yes | No | No |
| Customer / assigned courier | Own order only | No | No |
| Inactive or unrelated staff | No staff-wide access | No | No |

## Required staging tests

1. Apply this migration only to an isolated staging database restored from the verified schema baseline.
2. Confirm a non-Super-Admin call to `super_admin_list_contact_phone_access()` fails.
3. Confirm a non-Super-Admin call to `super_admin_set_contact_phone_access(...)` fails.
4. Confirm the Super Admin can grant and revoke an active admin/operator/supervisor.
5. Confirm the allowed staff member receives phone values from `get_order_contacts()`, while an unallowed staff member receives NULL phone fields.
6. Confirm Super Admin always receives phone values; customers and assigned couriers receive names only.
7. Deactivate or change the role of an allowed staff member and confirm the trigger removes the allowlist entry and phone access is denied.
8. Confirm direct SELECT on `order_contacts` remains denied to anon/authenticated, while existing service-role integrations continue to work.
9. Confirm each grant/revoke creates an `admin_audit_logs` entry.
10. Confirm the Flutter switch appears only in the Super Admin staff-management view and is unavailable for inactive staff.

## Safety

This migration has not been applied to Production. Do not apply it until the staging baseline is restored and all runtime checks pass. The SQL parser and Flutter CI checks are necessary but do not replace runtime role-matrix testing.
