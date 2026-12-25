-- Telegram-only onboarding and courier applications.
-- Existing app-linked accounts continue to work; new Telegram users get a Supabase Auth
-- identity after explicitly sharing their own Telegram contact.

create or replace function public.telegram_bot_link_chat(p_chat_id bigint, p_user_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_chat_id is null or p_chat_id <= 0 or p_user_id is null then
    raise exception 'invalid Telegram identity';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'profile missing';
  end if;

  insert into public.telegram_chat_links(user_id, telegram_chat_id, linked_at)
  values (p_user_id, p_chat_id, now())
  on conflict (user_id) do update
    set telegram_chat_id = excluded.telegram_chat_id, linked_at = now();
  return true;
end;
$function$;

create or replace function public.telegram_bot_request_courier(p_chat_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid;
  v_role public.app_role;
  v_review public.courier_review_status;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;
  if v_uid is null then raise exception 'Telegram user is not registered'; end if;

  select p.role, p.courier_review into v_role, v_review
  from public.profiles p where p.id = v_uid for update;
  if not found then raise exception 'profile missing'; end if;

  if v_role = 'admin'::public.app_role then
    raise exception 'administrator cannot apply as courier';
  end if;
  if v_role = 'courier'::public.app_role and v_review = 'approved'::public.courier_review_status then
    return pg_catalog.jsonb_build_object('success', true, 'review', 'approved');
  end if;

  update public.profiles
     set role = 'courier'::public.app_role,
         courier_enabled = true,
         courier_review = 'pending'::public.courier_review_status,
         is_available = false,
         updated_at = now()
   where id = v_uid;

  return pg_catalog.jsonb_build_object('success', true, 'review', 'pending');
end;
$function$;

revoke all on function public.telegram_bot_link_chat(bigint, uuid) from public, anon, authenticated;
grant execute on function public.telegram_bot_link_chat(bigint, uuid) to service_role;
revoke all on function public.telegram_bot_request_courier(bigint) from public, anon, authenticated;
grant execute on function public.telegram_bot_request_courier(bigint) to service_role;
