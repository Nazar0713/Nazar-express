-- Run only against a disposable/staging database after the Telegram
-- webhook lease migration has been applied. The transaction always rolls back.
begin;
select set_config('request.jwt.claims', '{"role":"service_role"}', true);

do $schema_check$
begin
  if to_regclass('public.telegram_order_requests') is null then
    raise exception 'telegram_order_requests table is missing';
  end if;
  if to_regprocedure('public.telegram_bot_create_order(bigint,text,text,text,integer,text,text,text,text,text,bigint)') is null then
    raise exception 'idempotent telegram_bot_create_order signature is missing';
  end if;
end;
$schema_check$;

do $test$
declare
  v_result jsonb;
  v_token_one uuid;
  v_token_two uuid;
  v_ok boolean;
  v_id bigint := 987654321012345;
  v_expiry_id bigint := 987654321012346;
begin
  v_result := public.claim_telegram_update_v2(v_id);
  if v_result->>'status' <> 'claimed' then
    raise exception 'expected first claim, got %', v_result;
  end if;
  v_token_one := (v_result->>'claim_token')::uuid;

  v_result := public.claim_telegram_update_v2(v_id);
  if v_result->>'status' <> 'busy' then
    raise exception 'expected active lease to be busy, got %', v_result;
  end if;

  v_ok := public.release_telegram_update_v2(v_id, v_token_one);
  if not v_ok then raise exception 'release should shorten the matching lease'; end if;

  v_result := public.claim_telegram_update_v2(v_id);
  if v_result->>'status' <> 'claimed' then
    raise exception 'expected released update to be reclaimable, got %', v_result;
  end if;
  v_token_two := (v_result->>'claim_token')::uuid;

  v_ok := public.complete_telegram_update_v2(v_id, v_token_two);
  if not v_ok then raise exception 'current claim should complete'; end if;

  v_result := public.claim_telegram_update_v2(v_id);
  if v_result->>'status' <> 'processed' then
    raise exception 'completed update must remain deduplicated, got %', v_result;
  end if;

  v_result := public.claim_telegram_update_v2(v_expiry_id);
  if v_result->>'status' <> 'claimed' then
    raise exception 'expected initial expiring-lease claim, got %', v_result;
  end if;
  v_token_one := (v_result->>'claim_token')::uuid;

  update public.telegram_processed_updates
  set lease_expires_at = now() - interval '1 second'
  where update_id = v_expiry_id;

  v_result := public.claim_telegram_update_v2(v_expiry_id);
  if v_result->>'status' <> 'claimed' then
    raise exception 'expired lease must be reclaimable, got %', v_result;
  end if;
  v_token_two := (v_result->>'claim_token')::uuid;

  if v_token_one = v_token_two then
    raise exception 'reclaim must rotate the fencing token';
  end if;

  v_ok := public.release_telegram_update_v2(v_expiry_id, v_token_one);
  if v_ok then raise exception 'stale token must not release a newer claim'; end if;

  v_ok := public.complete_telegram_update_v2(v_expiry_id, v_token_two);
  if not v_ok then raise exception 'new claim token should complete'; end if;
end;
$test$;

rollback;
