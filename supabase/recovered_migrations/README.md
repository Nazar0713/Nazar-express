# Recovered Production SQL evidence — not runnable migrations

This directory contains SQL text recovered from the Production Supabase migration registry and preserved for review only.

- Source branch: recovery/production-migration-archive
- Source snapshot: 2027-01-01
- Files: 31
- These files are evidence, not an execution sequence.
- Do not copy these files into supabase/migrations/.
- Do not run them against Production or staging as a batch.
- Do not mark any migration as applied or alter Supabase migration history.
- Review dependencies, active-file differences, roles, RLS, triggers and function grants before designing an isolated staging baseline.

The active test branch contains 45 migration files. Eleven active files were flagged in the source reconciliation report for SQL differences from Production statements. This archive alone does not resolve those differences.

Full evidence and flagged-file list:
supabase/recovered_migrations/CURRENT_RECONCILIATION_2027-01-01.md
