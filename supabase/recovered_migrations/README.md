# Production migration recovery archive

## Purpose
This directory contains SQL recovered from the Production project's own
`supabase_migrations.schema_migrations.statements[1]` records. It is an
archive for reconciliation and review, not an instruction to apply these
files to any database.

## Recovered records

| Production version | Recorded name | Archive file |
|---|---|---|
| 20261222193741 | create_nazar_express_ai_team | 20261222193741_create_nazar_express_ai_team.sql |
| 20261225172152 | 20261225180000_telegram_account_linking | 20261225172152_20261225180000_telegram_account_linking.sql |
| 20261225172157 | 20261225210000_telegram_webhook_idempotency | 20261225172157_20261225210000_telegram_webhook_idempotency.sql |
| 20261225172203 | 20261226090000_telegram_logistics_bot | 20261225172203_20261226090000_telegram_logistics_bot.sql |
| 20261225172208 | 20261226100000_telegram_message_outbox | 20261225172208_20261226100000_telegram_message_outbox.sql |
| 20261225190231 | telegram_webhook_retry_recovery_and_trigger_permissions | 20261225190231_telegram_webhook_retry_recovery_and_trigger_permissions.sql |
| 20261225190311 | preserve_customer_role_for_telegram_couriers | 20261225190311_preserve_customer_role_for_telegram_couriers.sql |

## Provenance and limitations
- Source: Production database migration history, not SQL Editor text history.
- The SQL statements were read from the recorded migration rows and stored
  as UTF-8 files.
- This preserves the recorded SQL text; it does not prove that replaying it
  against a blank database is safe or sufficient.
- Production migration versions and recorded names are not always identical
  to the filename conventions currently used in Git.
- Dependencies, ordering, duplicate objects, current branch drift, and missing
  non-recovered migrations still require reconciliation.

## Safety
- Do not apply these archive files to Production.
- Do not mark migrations as applied manually.
- Do not copy these files into the active migration directory until the full
  migration history has been mapped and reviewed.
- Test only in the separate empty Security Test project after a complete,
  ordered reconstruction is prepared.
- No Production schema or data was changed during recovery.
