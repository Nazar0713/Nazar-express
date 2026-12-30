# Isolated Supabase CI

This directory is used only by the disposable GitHub Actions local Supabase replay job. The job starts a local Docker stack, applies the repository migrations to its empty local database, and runs SQL assertions. It has no Staging or Production credentials and does not link to a hosted Supabase project.
