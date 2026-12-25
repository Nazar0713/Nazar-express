-- Durable Telegram delivery outbox with retryable leases.
create table if not exists public.telegram_message_outbox (
  id bigint generated always as identity primary key,
  order_id uuid references public.orders(id) on delete cascade,
  telegram_chat_id bigint not null check (telegram_chat_id > 0),
  event_type text not null,
  dedupe_key text not null unique,
  message_text text not null,
  status text not null default 'pending' check (status in ('pending','processing','sent','dead')),
  attempts integer not null default 0 check (attempts >= 0),
  available_at timestamptz not null default now(),
  lease_until timestamptz,
  sent_at timestamptz,
  last_error text,
  created_at timestamptz not null default now()
);
create index if not exists telegram_message_outbox_ready_idx
  on public.telegram_message_outbox(status, available_at, id)
  where status in ('pending','processing');

alter table public.telegram_message_outbox enable row level security;
revoke all on public.telegram_message_outbox from public, anon, authenticated;
grant all on public.telegram_message_outbox to service_role;

create or replace function public.enqueue_telegram_message(
  p_order_id uuid, p_chat_id bigint, p_event_type text,
  p_dedupe_key text, p_message_text text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if p_chat_id is null or p_chat_id <= 0 or p_message_text is null or pg_catalog.length(p_message_text) = 0 then
    return;
  end if;
  insert into public.telegram_message_outbox(
    order_id, telegram_chat_id, event_type, dedupe_key, message_text
  ) values (p_order_id, p_chat_id, p_event_type, p_dedupe_key, p_message_text)
  on conflict (dedupe_key) do nothing;
end;
$function$;

create or replace function public.enqueue_order_telegram_events()
returns trigger
language plpgsql
security definer
set search_path = ''
set row_security = 'off'
as $function$
declare
  v_chat bigint;
  v_status text := new.status::text;
  v_tracking text := coalesce(new.tracking_code, new.id::text);
begin
  if tg_op = 'INSERT' then
    select l.telegram_chat_id into v_chat
    from public.telegram_chat_links l where l.user_id = new.customer_id;
    if v_chat is not null then
      perform public.enqueue_telegram_message(
        new.id, v_chat, 'customer_order_created',
        new.id::text || ':' || v_chat::text || ':customer_order_created',
        'Nazar Express: buyurtmangiz qabul qilindi. Trek-kod: ' || v_tracking ||
        E'\nHolat: ' || v_status ||
        E'\nBuyurtmalar: /orders'
      );
    end if;

    for v_chat in
      select l.telegram_chat_id
      from public.telegram_chat_links l
      join public.profiles p on p.id = l.user_id
      where (p.role = 'courier'::public.app_role or p.courier_enabled = true)
        and p.courier_review = 'approved'::public.courier_review_status
        and p.is_available = true
    loop
      perform public.enqueue_telegram_message(
        new.id, v_chat, 'courier_new_order',
        new.id::text || ':' || v_chat::text || ':courier_new_order',
        'Yangi yuk mavjud! #' || v_tracking ||
        E'\n' || coalesce(new.pickup_address, 'Manzil kiritilmagan') ||
        ' → ' || coalesce(new.destination_address, 'Manzil kiritilmagan') ||
        E'\nOg‘irlik: ' || coalesce((new.weight_grams::numeric / 1000)::text || ' kg', '—') ||
        E'\nBuyurtmani botdagi /open bo‘limidan ko‘ring.'
      );
    end loop;
    return new;
  end if;

  if new.status is distinct from old.status or new.courier_id is distinct from old.courier_id then
    if new.customer_id is not null then
      select l.telegram_chat_id into v_chat
      from public.telegram_chat_links l where l.user_id = new.customer_id;
      if v_chat is not null then
        perform public.enqueue_telegram_message(
          new.id, v_chat, 'customer_order_status',
          new.id::text || ':' || v_chat::text || ':customer_status:' || v_status,
          'Nazar Express: buyurtma #' || v_tracking ||
          E'\nYangi holat: ' || v_status ||
          E'\nBuyurtmalar: /orders'
        );
      end if;
    end if;
    if new.courier_id is not null then
      select l.telegram_chat_id into v_chat
      from public.telegram_chat_links l where l.user_id = new.courier_id;
      if v_chat is not null then
        perform public.enqueue_telegram_message(
          new.id, v_chat, 'courier_order_status',
          new.id::text || ':' || v_chat::text || ':courier_status:' || v_status,
          'Nazar Express: sizga biriktirilgan buyurtma #' || v_tracking ||
          E'\nYangi holat: ' || v_status
        );
      end if;
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists orders_telegram_outbox_insert on public.orders;
create trigger orders_telegram_outbox_insert
after insert on public.orders
for each row execute function public.enqueue_order_telegram_events();

drop trigger if exists orders_telegram_outbox_update on public.orders;
create trigger orders_telegram_outbox_update
after update of status, courier_id on public.orders
for each row execute function public.enqueue_order_telegram_events();

create or replace function public.claim_telegram_outbox(p_limit integer default 20)
returns table (
  id bigint, telegram_chat_id bigint, message_text text, attempts integer
)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  return query
  with picked as (
    select o.id
    from public.telegram_message_outbox o
    where (
      (o.status = 'pending' and o.available_at <= now())
      or (o.status = 'processing' and o.lease_until < now())
    )
    order by o.id
    for update skip locked
    limit greatest(1, least(coalesce(p_limit, 20), 100))
  )
  update public.telegram_message_outbox o
     set status = 'processing', lease_until = now() + interval '2 minutes'
    from picked
   where o.id = picked.id
  returning o.id, o.telegram_chat_id, o.message_text, o.attempts;
end;
$function$;

create or replace function public.complete_telegram_outbox(p_id bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  update public.telegram_message_outbox
     set status = 'sent', sent_at = now(), lease_until = null, last_error = null
   where id = p_id and status = 'processing';
  return found;
end;
$function$;

create or replace function public.fail_telegram_outbox(p_id bigint, p_error text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare v_attempts integer;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  update public.telegram_message_outbox
     set attempts = attempts + 1,
         status = case when attempts + 1 >= 8 then 'dead' else 'pending' end,
         available_at = now() + make_interval(secs => least(3600, (30 * power(2, least(attempts, 7)))::integer)),
         lease_until = null,
         last_error = left(coalesce(p_error, 'Telegram delivery failed'), 500)
   where id = p_id and status = 'processing'
  returning attempts into v_attempts;
  return found;
end;
$function$;

revoke all on function public.enqueue_telegram_message(uuid,bigint,text,text,text) from public, anon, authenticated;
grant execute on function public.enqueue_telegram_message(uuid,bigint,text,text,text) to service_role;
revoke all on function public.claim_telegram_outbox(integer) from public, anon, authenticated;
grant execute on function public.claim_telegram_outbox(integer) to service_role;
revoke all on function public.complete_telegram_outbox(bigint) from public, anon, authenticated;
grant execute on function public.complete_telegram_outbox(bigint) to service_role;
revoke all on function public.fail_telegram_outbox(bigint,text) from public, anon, authenticated;
grant execute on function public.fail_telegram_outbox(bigint,text) to service_role;
