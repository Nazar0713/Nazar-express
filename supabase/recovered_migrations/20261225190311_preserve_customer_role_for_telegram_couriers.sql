-- RECOVERED FROM PRODUCTION supabase_migrations.schema_migrations
-- Version: 20261225190311
-- Name: preserve_customer_role_for_telegram_couriers
-- Recovery only: do not apply blindly. Review dependencies and compare with current branch first.

-- Preserve the customer's primary role when applying for courier access.
-- Courier capability is represented by courier_enabled, matching the existing app model.
create or replace function public.telegram_bot_request_courier(p_chat_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid;
  v_role public.app_role;
  v_enabled boolean;
  v_review public.courier_review_status;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram user is not registered'; end if;

  select p.role, p.courier_enabled, p.courier_review
    into v_role, v_enabled, v_review
  from public.profiles p where p.id = v_uid for update;
  if not found then raise exception 'profile missing'; end if;
  if v_role = 'admin'::public.app_role then
    raise exception 'administrator cannot apply as courier';
  end if;

  if coalesce(v_enabled, false) then
    return pg_catalog.jsonb_build_object('success', true, 'review', v_review::text);
  end if;

  update public.profiles
     set courier_enabled = true,
         courier_review = 'pending'::public.courier_review_status,
         is_available = false,
         updated_at = now()
   where id = v_uid;

  return pg_catalog.jsonb_build_object('success', true, 'review', 'pending');
end;
$function$;

create or replace function public.telegram_bot_set_availability(p_chat_id bigint, p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid;
  v_review public.courier_review_status;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram user is not registered'; end if;

  select courier_review into v_review
  from public.profiles
  where id = v_uid and courier_enabled = true
  for update;
  if not found or v_review <> 'approved'::public.courier_review_status then
    raise exception 'Only approved couriers may change availability';
  end if;

  update public.profiles
     set is_available = coalesce(p_available, false), updated_at = now()
   where id = v_uid;
  return pg_catalog.jsonb_build_object('success', true, 'is_available', coalesce(p_available, false));
end;
$function$;

revoke all on function public.telegram_bot_request_courier(bigint) from public, anon, authenticated;
grant execute on function public.telegram_bot_request_courier(bigint) to service_role;
revoke all on function public.telegram_bot_set_availability(bigint, boolean) from public, anon, authenticated;
grant execute on function public.telegram_bot_set_availability(bigint, boolean) to service_role;

