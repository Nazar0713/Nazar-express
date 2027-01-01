-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations.statements[1]
-- Version: 20270101103939
-- Name: telegram_bot_order_actions
-- Recovery archive only. Do not apply blindly.

create or replace function public.telegram_bot_order_action(p_chat_id bigint, p_order_id uuid, p_action text)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid;
begin
  select user_id into uid from public.telegram_chat_links where telegram_chat_id = p_chat_id;
  if uid is null then raise exception 'Telegram is not linked'; end if;
  -- the same rules as in the app apply, on behalf of the linked user
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', uid::text, true);
  if p_action = 'cancelled' then
    perform public.customer_cancel_order(p_order_id);
  else
    perform public.advance_delivery_status(p_order_id, p_action::public.order_status);
  end if;
end $$;
revoke all on function public.telegram_bot_order_action(bigint, uuid, text) from public, anon, authenticated;
grant execute on function public.telegram_bot_order_action(bigint, uuid, text) to service_role;