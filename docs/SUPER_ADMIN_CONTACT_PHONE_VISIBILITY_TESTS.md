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


## Local disposable Supabase CI result — 2027-01-01

The role matrix is now executed automatically against a disposable local Supabase
database in GitHub Actions. The run completed successfully:

- Workflow run: https://github.com/Nazar0713/Nazar-express/actions/runs/53095673599
- Schema restore: passed (20 public tables, 42 public functions, 21 policies,
  RLS enabled on all 20 public tables).
- PR #58 and PR #59 contact-privacy migrations applied successfully to the
  disposable database.
- Security assertions passed: private allowlist has RLS enabled, anon cannot
  execute the Super Admin grant RPC, and authenticated cannot directly SELECT
  `order_contacts`.
- Role matrix passed: Super Admin, allowed/unallowed staff, customer, assigned
  courier and unrelated user; non-Super-Admin grant denial; deactivation
  revocation; audit records.
- Flutter dependency resolution, Analyze and Tests passed.
- Disposable local Supabase was stopped successfully.

This is local CI evidence only. The managed staging project still has zero
public tables and zero public functions. No migrations have been applied to
managed staging or Production. The managed staging role-matrix and service-role
integration checks remain outstanding.


## Expanded local CI verification — Run #43

Workflow: https://github.com/Nazar0713/Nazar-express/actions/runs/53096112528

All three jobs completed successfully:
- Disposable local Supabase schema restore and cleanup.
- SQL parser.
- Flutter dependency resolution, Analyze and Tests.

The disposable local restore verified 20 public tables, 42 public functions,
21 policies and RLS on all 20 tables. Both contact privacy migrations applied
successfully. The expanded role matrix also passed the service_role check:
service_role retains SELECT access to `order_contacts` for trusted backend
integrations, while authenticated direct SELECT remains revoked. Customer,
assigned courier, unrelated user, allowed/unallowed staff, Super Admin,
non-Super-Admin denial, deactivation revocation and audit assertions passed.

This remains local CI evidence only. Managed staging still has no application
schema baseline; no application migration was applied to managed staging or
Production. Real Telegram / service backend end-to-end checks remain outstanding.
