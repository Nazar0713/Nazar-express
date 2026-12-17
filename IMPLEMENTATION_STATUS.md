# Nazar Express — implementation status

## Current project setup
- Mobile application: Flutter (`mobile/`)
- Backend and database: Supabase
- Build workflow: GitHub Actions (`.github/workflows/build-apk.yml`)

## Current MVP work
The repository currently contains an initial Flutter shell and a static web demo. The order creation, authentication, courier assignment, status updates, and delivery completion flows still need to be connected to Supabase and tested.

## Next implementation steps
1. Review the existing Supabase schema and migration files.
2. Implement and verify authentication and role-based profiles.
3. Implement order creation, open-order visibility, and atomic courier acceptance.
4. Implement delivery status changes and completion-code verification.
5. Test access policies and the Android build before release.

This file records the current development status; it does not claim that these workflows are already complete.
