-- Notify the customer after the assigned courier confirms delivery with the one-time code.
create or replace function public.confirm_delivery_code(
  p_order_id uuid,
  p_code text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_code public.delivery_codes%rowtype;
  v_normalized text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  v_normalized := upper(trim(coalesce(p_code, '')));
  if v_normalized !~ '^[0-9A-F]{8}$' then
    return jsonb_build_object('success', false, 'message', 'Kod noto‘g‘ri');
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
   for update;

  if not found then
    return jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  end if;

  if v_order.courier_id is distinct from auth.uid() then
    raise exception 'Only the assigned courier can confirm delivery';
  end if;

  if v_order.status <> 'awaiting_confirmation'::public.order_status then
    return jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  end if;

  select * into v_code
    from public.delivery_codes
   where order_id = p_order_id
   for update;

  if not found or v_code.consumed_at is not null
     or v_code.expires_at <= pg_catalog.now() or v_code.attempts >= 5 then
    return jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
  end if;

  update public.delivery_codes
     set attempts = attempts + 1
   where order_id = p_order_id;

  if v_code.code_hash <> encode(extensions.digest(v_normalized, 'sha256'), 'hex') then
    return jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  end if;

  update public.delivery_codes
     set consumed_at = pg_catalog.now()
   where order_id = p_order_id;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, auth.uid(), 'completed'::public.order_status, 'Yetkazib berish kodi bilan tasdiqlandi');

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (v_order.customer_id, p_order_id, 'order_status',
          'Buyurtma yetkazildi',
          'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma muvaffaqiyatli yakunlandi.');

  return jsonb_build_object('success', true, 'status', 'completed');
end;
$function$;

revoke all on function public.confirm_delivery_code(uuid,text) from public, anon;
grant execute on function public.confirm_delivery_code(uuid,text) to authenticated;
