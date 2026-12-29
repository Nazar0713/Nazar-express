-- Restore the agreed four-digit numeric receiver confirmation code.
-- Keep the existing authentication, validation, expiry, attempt limit and hashed storage.
create or replace function public.create_order(
  p_pickup_address text,
  p_destination_address text,
  p_parcel_description text,
  p_sender_name text,
  p_sender_phone text,
  p_recipient_name text,
  p_recipient_phone text,
  p_weight_grams integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_order_id uuid;
  v_tracking_code text;
  v_delivery_code text;
  v_random_bytes bytea;
  v_random_value bigint;
  v_sender_digits text := pg_catalog.regexp_replace(coalesce(p_sender_phone, ''), '[^0-9]', '', 'g');
  v_recipient_digits text := pg_catalog.regexp_replace(coalesce(p_recipient_phone, ''), '[^0-9]', '', 'g');
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles p where p.id = v_uid
  ) then
    raise exception 'Foydalanuvchi profili topilmadi';
  end if;

  if public.is_admin() then
    raise exception 'Administrator akkaunti orqali mijoz buyurtmasi yaratib bo‘lmaydi';
  end if;

  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_address, ''))) not between 5 and 300
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_parcel_description, ''))) not between 2 and 500
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_sender_name, ''))) not between 2 and 100
     or pg_catalog.length(pg_catalog.btrim(coalesce(p_recipient_name, ''))) not between 2 and 100
     or pg_catalog.length(v_sender_digits) not between 9 and 15
     or pg_catalog.length(v_recipient_digits) not between 9 and 15 then
    raise exception 'Buyurtma ma’lumotlarini tekshiring: manzil, ism va telefon raqamlari to‘liq bo‘lishi kerak';
  end if;

  if p_weight_grams is not null and (p_weight_grams < 1 or p_weight_grams > 100000) then
    raise exception 'Jo‘natma og‘irligi 1–100000 gramm oralig‘ida bo‘lishi kerak';
  end if;

  insert into public.orders (
    customer_id, pickup_address, destination_address,
    parcel_description, weight_grams
  )
  values (
    v_uid,
    pg_catalog.btrim(p_pickup_address),
    pg_catalog.btrim(p_destination_address),
    pg_catalog.btrim(p_parcel_description),
    p_weight_grams
  )
  returning id, tracking_code into v_order_id, v_tracking_code;

  insert into public.order_contacts (
    order_id, sender_name, sender_phone, recipient_name, recipient_phone
  )
  values (
    v_order_id,
    pg_catalog.btrim(p_sender_name),
    pg_catalog.btrim(p_sender_phone),
    pg_catalog.btrim(p_recipient_name),
    pg_catalog.btrim(p_recipient_phone)
  );

  -- Generate a four-digit code from cryptographically secure random bytes.
  v_random_bytes := extensions.gen_random_bytes(4);
  v_random_value :=
      pg_catalog.get_byte(v_random_bytes, 0)::bigint * 16777216
    + pg_catalog.get_byte(v_random_bytes, 1)::bigint * 65536
    + pg_catalog.get_byte(v_random_bytes, 2)::bigint * 256
    + pg_catalog.get_byte(v_random_bytes, 3)::bigint;
  v_delivery_code := pg_catalog.lpad((v_random_value % 10000)::text, 4, '0');

  insert into public.delivery_codes (
    order_id, code_hash, expires_at, attempts, consumed_at
  )
  values (
    v_order_id,
    encode(extensions.digest(v_delivery_code, 'sha256'), 'hex'),
    pg_catalog.now() + interval '48 hours',
    0,
    null
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'tracking_code', v_tracking_code,
    'delivery_code', v_delivery_code
  );
end;
$function$;

revoke all on function public.create_order(text,text,text,text,text,text,text,integer) from public, anon;
grant execute on function public.create_order(text,text,text,text,text,text,text,integer) to authenticated;
