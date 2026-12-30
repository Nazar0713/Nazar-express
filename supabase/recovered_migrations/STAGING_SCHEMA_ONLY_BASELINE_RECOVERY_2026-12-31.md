# Staging schema-only baseline recovery — 2026-12-31

## Current state verified
- Production project ref: `gngzbkqmgmouelsvtjqo`.
- Staging project ref: `ehjrgbbswebiqfyuwbmm`.
- Production migration registry: 58 entries.
- Staging migration registry: 0 entries.
- Staging `public` schema: no tables.
- Production contains real application rows. They must not be copied to staging.
- No database writes were made during this inspection.

## Supported extraction route
The Supabase documentation describes exporting the current remote schema as declarative SQL files using the Supabase CLI:

```bash
supabase link --project-ref gngzbkqmgmouelsvtjqo
supabase db schema declarative generate --remote
```

This produces per-object schema files. The CLI must be authenticated and the resulting files must be reviewed before they are used. This command is a schema extraction operation; it is not a request to copy Production table data.

For a migration-style baseline, Supabase documents `supabase db pull --remote` when local migration history and the remote schema have been reconciled. Do not use this blindly here: the repository's migration history is known to differ from Production's 58 recorded versions, so the resulting baseline must be reviewed and clearly marked as a snapshot/baseline rather than pretending it reconstructs the original migration sequence.

## Why this has not been run here
The available connected Supabase operations expose SQL execution, table metadata, and migration history, but not a remote schema-dump/download operation or a local Supabase CLI shell. The available runtime also has no `supabase`, `pg_dump`, or `psql` executable. Therefore an exact complete schema dump cannot responsibly be produced through the current tools.

## Required safe procedure
1. Run the documented CLI export against Production with read-only schema extraction only.
2. Review generated SQL for application schemas, functions, triggers, RLS policies, grants, extensions, and dependencies.
3. Remove any seed/data statements and ensure no user, customer, order, notification, Telegram, or audit rows are exported.
4. Commit the reviewed schema-only baseline to a dedicated Git branch. Preserve the original migration archive and do not rewrite historical migration records.
5. Apply the baseline to the separate staging project only after checking that the target is exactly `ehjrgbbswebiqfyuwbmm`.
6. Verify table, function, trigger, policy, and grant inventories against Production. Do not require data row counts to match.
7. Only then add and test the delivery-confirmation and contact-privacy changes in staging.

## Prohibited shortcuts
- Do not replay all current `supabase/migrations` files against the empty staging project without dependency and version reconciliation.
- Do not copy Production data or Auth users.
- Do not mark migrations applied merely to silence history drift.
- Do not run `db push`, `migration repair`, or apply any migration to Production as part of this recovery.
- Do not merge PR #52 until staging tests pass and the user explicitly approves.

## Result
Staging remains empty and unchanged. Production remains unchanged. The next required artifact is a reviewed schema-only export generated with the Supabase CLI, because the current connected toolset cannot create that export itself.
