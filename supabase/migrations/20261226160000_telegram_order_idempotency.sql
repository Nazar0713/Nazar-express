-- Prevent duplicate Telegram-created orders when Telegram retries an update
-- after the database committed but the HTTP response was lost.

create table if not exists public.telegram_order_requests (
  update_id bigint primary key check (update_id > 0),
  telegram_chat_id bigint not null check (telegram_chat_id > 0),
  status text not null default 'processing'
    check (status in ('processing', 'completed')),
  result jsonb,
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  constraint telegram_order_requests_completion_check check (
    (status = 'processing' and result is null and completed_at is null)
    or
    (status = 'completed' and result is not null and completed_at is not null)
  )
);

alter table public.telegram_order_requests enable row level security;
revoke all on public.telegram_order_requests from public, anon, authenticated;
grant all on public.telegram_order_requests to service_role;

create or replace function public.telegram_bot_create_order(
  p_chat_id bigint,
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_weight_grams integer,
  p_transport_mode text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text,
  p_update_id bigint
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid;
  v_order_id uuid;
  v_tracking_code text;
  v_claimed boolean := false;
  v_existing_chat_id bigint;
  v_existing_status text;
  v_existing_result jsonb;
  v_result jsonb;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone,''),'[^0-9]','','g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone,''),'[^0-9]','','g');
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  if p_update_id is null or p_update_id <= 0 then
    raise exception 'valid Telegram update id required';
  end if;

  -- The unique update_id insert serializes concurrent retries. If the first
  -- transaction commits, the retry reads its stored result. If it rolls back,
  -- this transaction can insert and perform the operation itself.
  insert into public.telegram_order_requests(update_id, telegram_chat_id)
  values (p_update_id, p_chat_id)
  on conflict (update_id) do nothing
  returning true into v_claimed;

  if not coalesce(v_claimed, false) then
    select telegram_chat_id, status, result
      into v_existing_chat_id, v_existing_status, v_existing_result
    from public.telegram_order_requests
    where update_id = p_update_id;

    if not found or v_existing_chat_id <> p_chat_id then
      raise exception 'Telegram update identity conflict';
    end if;

    if v_existing_status = 'completed' then
      return v_existing_result;
    end if;

    -- A committed processing-only row should not occur because this function
    -- writes the request and order in one database transaction.
    raise exception 'Telegram order request is not complete; retry later';
  end if;

  select l.user_id into v_uid
  from public.telegram_chat_links l
  where l.telegram_chat_id = p_chat_id;

  if v_uid is null then raise exception 'Telegram akkaunti ilovaga ulanmagan'; end if;
  if not exists(select 1 from public.profiles p where p.id = v_uid) then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;
  if exists(
    select 1 from public.profiles p
    where p.id = v_uid
      and p.role not in ('customer'::public.app_role, 'courier'::public.app_role)
  ) then
    raise exception 'Administrator akkaunti orqali buyurtma yaratib bo‘lmaydi';
  end if;

  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address,''))) not between 5 and 300
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address,''))) not between 5 and 300
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description,''))) not between 2 and 500
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name,''))) not between 2 and 100
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name,''))) not between 2 and 100
    or pg_catalog.length(v_sender_digits) not between 9 and 15
    or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
    raise exception 'Buyurtma ma’lumotlarini tekshiring';
  end if;

  if p_weight_grams is null or p_weight_grams < 1 or p_weight_grams > 100000 then
    raise exception 'Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;
  if p_transport_mode is null or p_transport_mode not in ('car','scooter','foot') then
    raise exception 'Transport turi noto‘g‘ri';
  end if;

  insert into public.orders(
    customer_id, pickup_address, destination_address,
    parcel_description, weight_grams, transport_mode
  )
  values (
    v_uid, pg_catalog.btrim(p_pickup_address),
    pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description),
    p_weight_grams, p_transport_mode
  )
  returning id, tracking_code into v_order_id, v_tracking_code;

  insert into public.order_contacts(
    order_id, sender_name, sender_phone, recipient_name, recipient_phone
  )
  values (
    v_order_id, pg_catalog.btrim(p_sender_name), pg_catalog.btrim(p_sender_phone),
    pg_catalog.btrim(p_recipient_name), pg_catalog.btrim(p_recipient_phone)
  );

  v_result := pg_catalog.jsonb_build_object(
    'success', true, 'order_id', v_order_id, 'tracking_code', v_tracking_code
  );

  update public.telegram_order_requests
  set status = 'completed', result = v_result, completed_at = now()
  where update_id = p_update_id and telegram_chat_id = p_chat_id;

  return v_result;
end;
$function$;

revoke all on function public.telegram_bot_create_order(
  bigint, text, text, text, integer, text, text, text, text, text, bigint
) from public, anon, authenticated;
grant execute on function public.telegram_bot_create_order(
  bigint, text, text, text, integer, text, text, text, text, text, bigint
) to service_role;
