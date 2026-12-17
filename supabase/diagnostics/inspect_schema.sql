-- Nazar Express: read-only Supabase schema inspection
-- This query does not create, change, or delete database objects.
select jsonb_pretty(
  jsonb_build_object(
    'tables', (
      select coalesce(jsonb_agg(
        jsonb_build_object(
          'table', t.table_name,
          'rls_enabled', c.relrowsecurity,
          'columns', (
            select coalesce(jsonb_agg(
              jsonb_build_object(
                'name', col.column_name,
                'type', col.data_type,
                'nullable', col.is_nullable,
                'default', col.column_default
              ) order by col.ordinal_position
            ), '[]'::jsonb)
            from information_schema.columns col
            where col.table_schema = 'public'
              and col.table_name = t.table_name
          )
        ) order by t.table_name
      ), '[]'::jsonb)
      from information_schema.tables t
      join pg_namespace n on n.nspname = t.table_schema
      join pg_class c on c.relnamespace = n.oid and c.relname = t.table_name
      where t.table_schema = 'public'
        and t.table_type = 'BASE TABLE'
    ),
    'policies', (
      select coalesce(jsonb_agg(
        jsonb_build_object(
          'table', schemaname || '.' || tablename,
          'name', policyname,
          'command', cmd,
          'roles', roles,
          'using', qual,
          'with_check', with_check
        ) order by tablename, policyname
      ), '[]'::jsonb)
      from pg_policies
      where schemaname = 'public'
    ),
    'functions', (
      select coalesce(jsonb_agg(
        jsonb_build_object(
          'name', p.proname,
          'arguments', pg_get_function_identity_arguments(p.oid),
          'security_definer', p.prosecdef,
          'definition', pg_get_functiondef(p.oid)
        ) order by p.proname
      ), '[]'::jsonb)
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public'
        and p.proname in ('accept_order', 'handle_new_user')
    ),
    'triggers', (
      select coalesce(jsonb_agg(
        jsonb_build_object(
          'table', event_object_table,
          'name', trigger_name,
          'event', event_manipulation,
          'timing', action_timing,
          'statement', action_statement
        ) order by event_object_table, trigger_name
      ), '[]'::jsonb)
      from information_schema.triggers
      where trigger_schema = 'public'
    )
  )
) as schema_report;
