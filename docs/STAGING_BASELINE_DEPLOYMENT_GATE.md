# Staging baseline deployment gate

## Verified candidate

- Source run: https://github.com/Nazar0713/Nazar-express/actions/runs/53098031047
- Artifact: `nazar-express-staging-baseline-candidate`
- Artifact id: `18385615698`
- ZIP SHA-256: `2e002ea68b0a2d9e71d4732aa10a135880c209368484ca349ac6d5301ddd08ed`
- Sanitized SQL SHA-256 (verified locally against the same source dump and sanitizer): `ffd39dbde6d72420f4f41833b05c61f0da817fe138e3bbcc62532d8ca24efed9`
- SQL contents: 20 public tables, 42 functions, 21 policies, 8 triggers, RLS on 20 tables.
- The disposable local Supabase restore completed successfully, including cleanup.

## Existing managed staging state

Project ref: `ehjrgbbswebiqfyuwbmm`

The project remains isolated and currently has zero public application tables and zero public application functions. Its only migration ledger entry is:

`20270101045944 staging_revoke_postgres_public_default_privileges`

No baseline SQL has been applied to this managed project.

## Deployment guard

Workflow: `.github/workflows/apply-staging-schema-baseline.yml`

It is manual-only and requires:
- GitHub Actions environment `staging`.
- Environment secret `STAGING_DB_URL` that connects specifically to project ref `ehjrgbbswebiqfyuwbmm`.
- Manual input confirming the exact project ref.
- Preflight assertion that public has 0 tables, 0 functions, and exactly the expected preflight migration.
- Artifact checksum verification.
- Atomic SQL application.
- Postflight assertion of 20 tables, 42 functions, 21 policies, 20 RLS-enabled tables, and 8 triggers.

The workflow has not been dispatched. The required environment secret has not been verified to exist, and no credentials were read or exposed in chat.

## Migration ordering caveat — do not ignore

The existing contact migrations in PRs #58/#59 have timestamps `20261231180000` and `20270101070000`, while the already-applied staging preflight migration is `20270101045944`. The staging baseline is assigned `20270101090000` in the guarded workflow. Therefore the original contact migration timestamps sort before the baseline, despite the baseline needing to exist first.

Do not apply PR #58/#59 through `db push` until this ordering is resolved. For managed staging, create staging-only migration copies with timestamps after the baseline (for example `20270101091000` and `20270101092000`) and record those staging-specific versions, or formally re-version the PR migrations and re-run all CI. Do not put a staging-only baseline migration in the normal production migration chain.

## Security note

The baseline restores the current Production schema as a starting point. That schema grants authenticated SELECT on `public.order_contacts`; PR #58 must be applied immediately afterward before any real user data or user testing is introduced. Staging remains empty, and the deployment workflow is gated. PR #58/#59 and their staging runtime tests are still required.

Production has not been changed.
