-- RECOVERED FROM PRODUCTION supabase_migrations.schema_migrations
-- Version: 20261225190231
-- Name: telegram_webhook_retry_recovery_and_trigger_permissions
-- Recovery only: do not apply blindly. Review dependencies and compare with current branch first.

-- Allow Telegram to retry an update when processing failed after it was claimed.
-- The Edge Function calls this only from its failure path.
create or replace function public.release_telegram_update(p_update_id bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_count integer;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_update_id is null or p_update_id <= 0 then
    return false;
  end if;
  delete from public.telegram_processed_updates where update_id = p_update_id;
  get diagnostics v_count = row_count;
  return v_count > 0;
end;
$function$;

revoke all on function public.release_telegram_update(bigint) from public, anon, authenticated;
grant execute on function public.release_telegram_update(bigint) to service_role;

-- Trigger functions are invoked by PostgreSQL triggers, not by PostgREST clients.
-- Remove direct API execution to close the exposed SECURITY DEFINER surface.
revoke all on function public.enqueue_order_telegram_events() from public, anon, authenticated;

