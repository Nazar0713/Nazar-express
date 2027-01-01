-- Operator cancellation requires a recorded reason.
-- Required dependency: customer preference migration must run first.
do $preflight$
begin
  if not exists (
    select 1
      from information_schema.columns
     where table_schema = 'public'
       and table_name = 'profiles'
       and column_name = 'requires_delivery_code'
  ) or not exists (
    select 1
      from information_schema.columns
     where table_schema = 'public'
       and table_name = 'orders'
       and column_name = 'requires_delivery_code'
  ) then
    raise exception 'Missing delivery-code preference columns. Apply 20261226130000_customer_delivery_code_preference.sql first.';
  end if;
end;
$preflight$;

-- Existing open orders have their legacy delivery codes invalidated; the current
-- request_delivery_confirmation RPC issues a fresh four-digit numeric code.
-- Test branch only. Do not apply to production without staging and backup approval.

create or replace function public.admin_manage_order(
  p_order_id uuid,
  p_action text,
  p_courier_id uuid default null,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_previous_courier uuid;
  v_next_status public.order_status;
  v_note text;
  v_actor_label text;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin','operator']::text[]) then
    raise exception 'Bu amal uchun vakolat yetarli emas.';
  end if;

  if p_action is null or p_action not in ('assign','cancel','fail') then
    raise exception 'Buyurtma amali noto‘g‘ri.';
  end if;

  if p_action = 'fail'
     and not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Operator buyurtmani muvaffaqiyatsiz deb belgilay olmaydi.';
  end if;

  if p_action = 'cancel'
     and pg_catalog.length(pg_catalog.btrim(coalesce(p_note, ''))) not between 5 and 300 then
    raise exception 'Buyurtmani bekor qilish sababi 5–300 belgi bo‘lishi shart.';
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Buyurtma topilmadi.';
  end if;

  v_previous_courier := v_order.courier_id;
  v_note := left(coalesce(nullif(trim(p_note), ''), 'Administrator action'), 300);
  v_actor_label := case
    when public.has_staff_role(array['operator']::text[]) then 'Operator'
    else 'Administrator'
  end;

  if p_action = 'assign' then
    if p_courier_id is null then
      raise exception 'Kuryer tanlanishi shart.';
    end if;

    if v_order.status not in (
      'pending'::public.order_status,
      'assigned'::public.order_status
    ) then
      raise exception 'Kuryer faqat olib ketishdan oldin biriktiriladi.';
    end if;

    if not exists (
      select 1
        from public.profiles p
       where p.id = p_courier_id
         and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
         and p.courier_review = 'approved'::public.courier_review_status
    ) then
      raise exception 'Faqat tasdiqlangan kuryerga buyurtma biriktirish mumkin.';
    end if;

    update public.orders
       set courier_id = p_courier_id,
           status = 'assigned'::public.order_status,
           updated_at = pg_catalog.now()
     where id = p_order_id;

    insert into public.order_events(order_id, actor_id, status, note)
    values (p_order_id, (select auth.uid()), 'assigned'::public.order_status, v_note);

    if v_previous_courier is distinct from p_courier_id then
      insert into public.notifications(recipient_id, order_id, notification_type, title, body)
      values (
        p_courier_id, p_order_id, 'order_assigned',
        'Buyurtma biriktirildi', 'Administrator Sizga buyurtma biriktirdi.'
      );

      if v_previous_courier is not null then
        insert into public.notifications(recipient_id, order_id, notification_type, title, body)
        values (
          v_previous_courier, p_order_id, 'order_reassigned',
          'Buyurtma boshqa kuryerga berildi', 'Buyurtma boshqa kuryerga biriktirildi.'
        );
      end if;
    end if;

    insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
    values (
      (select auth.uid()), 'order_assign', p_courier_id,
      pg_catalog.jsonb_build_object(
        'order_id', p_order_id,
        'previous_courier_id', v_previous_courier,
        'note', v_note
      )
    );

    return pg_catalog.jsonb_build_object(
      'success', true, 'status', 'assigned', 'courier_id', p_courier_id
    );
  end if;

  if v_order.status in (
    'completed'::public.order_status,
    'cancelled'::public.order_status,
    'failed'::public.order_status
  ) then
    raise exception 'Yakunlangan buyurtma holatini o‘zgartirib bo‘lmaydi.';
  end if;

  -- Operators may cancel only before pickup; administrators retain the wider
  -- existing cancellation scope. Operators can never mark an order as failed.
  if p_action = 'cancel'
     and public.has_staff_role(array['operator']::text[])
     and v_order.status not in (
       'pending'::public.order_status,
       'assigned'::public.order_status
     ) then
    raise exception 'Operator buyurtmani faqat kuryer olib ketishidan oldin bekor qilishi mumkin.';
  end if;

  if p_action = 'cancel' then
    v_next_status := 'cancelled'::public.order_status;
  else
    v_next_status := 'failed'::public.order_status;
  end if;

  update public.orders
     set status = v_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), v_next_status, v_note);

  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (
    v_order.customer_id, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
    case when p_action = 'cancel'
      then v_actor_label || ' buyurtmani bekor qildi. Sabab: ' || v_note
      else 'Buyurtma muvaffaqiyatsiz deb belgilandi.'
    end
  );

  if v_previous_courier is not null then
    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (
      v_previous_courier, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
      case when p_action = 'cancel'
        then v_actor_label || ' buyurtmani bekor qildi. Sabab: ' || v_note
        else 'Buyurtma muvaffaqiyatsiz deb belgilandi.'
      end
    );
  end if;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()), 'order_' || p_action, v_order.customer_id,
    pg_catalog.jsonb_build_object(
      'order_id', p_order_id,
      'previous_status', v_order.status,
      'new_status', v_next_status,
      'courier_id', v_previous_courier,
      'reason', case when p_action = 'cancel' then v_note else null end,
      'note', v_note
    )
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', v_next_status);
end;
$function$;

revoke all on function public.admin_manage_order(uuid,text,uuid,text) from public, anon;
grant execute on function public.admin_manage_order(uuid,text,uuid,text) to authenticated;

-- Invalidate any still-active legacy codes for open orders, including codes
-- generated by the old eight-character implementation. Couriers can request a
-- fresh four-digit numeric code when the order reaches the confirmation stage.
delete from public.delivery_codes dc
using public.orders o
where dc.order_id = o.id
  and dc.consumed_at is null
  and o.requires_delivery_code is true
  and o.status in (
    'pending'::public.order_status,
    'assigned'::public.order_status,
    'picked_up'::public.order_status,
    'in_transit'::public.order_status,
    'awaiting_confirmation'::public.order_status
  );

-- Reassert the customer preference at the database boundary. The deployed
-- Production RPC may predate the preference-aware implementation, so merely
-- checking that the current definition contains a four-digit regex is not enough.
-- A customer who opted out must never be asked for or forced to enter a code.

create or replace function public.request_delivery_confirmation(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_code text;
  v_bytes bytea;
  v_number bigint;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Buyurtma topilmadi.';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Faqat biriktirilgan kuryer bu amalni bajarishi mumkin.';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Kuryer tasdiqlangan bo‘lishi kerak.';
  end if;

  if v_order.requires_delivery_code is not true then
    raise exception 'Bu buyurtmada mijoz tasdiqlash kodini o‘chirgan.';
  end if;

  if v_order.status not in (
    'in_transit'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Tasdiqlash kodi faqat buyurtma yo‘lda yoki muddati tugagan kodni yangilash bosqichida so‘raladi.';
  end if;

  v_bytes := extensions.gen_random_bytes(4);
  v_number :=
      (pg_catalog.get_byte(v_bytes, 0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes, 1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes, 2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes, 3)::bigint;
  v_code := pg_catalog.lpad((v_number % 10000)::text, 4, '0');

  if exists (
    select 1
      from public.delivery_codes dc
     where dc.order_id = p_order_id
       and dc.consumed_at is null
       and dc.expires_at > pg_catalog.now()
  ) then
    raise exception 'Tasdiqlash kodi hali amal qiladi yoki urinishlar limiti tugagan. Keyinroq qayta urinib ko‘ring.';
  end if;

  delete from public.delivery_codes where order_id = p_order_id;
  insert into public.delivery_codes(order_id, code_hash, expires_at, attempts, consumed_at)
  values (
    p_order_id,
    encode(extensions.digest(v_code, 'sha256'), 'hex'),
    pg_catalog.now() + interval '24 hours',
    0,
    null
  );

  update public.orders
     set status = 'awaiting_confirmation'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'awaiting_confirmation'::public.order_status,
    '4 xonali yetkazib berish tasdiqlash kodi yuborildi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'delivery_confirmation',
    'Yetkazib berishni tasdiqlash kodi',
    'Kuryer buyurtmani topshirmoqda. 4 xonali tasdiqlash kodi: '
      || v_code
      || '. Kodni faqat buyurtmani qabul qilganingizdan keyin kuryerga ayting.'
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'status', 'awaiting_confirmation'
  );
end;
$function$;

revoke all on function public.request_delivery_confirmation(uuid) from public, anon;
grant execute on function public.request_delivery_confirmation(uuid) to authenticated;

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
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review = 'approved'::public.courier_review_status
  ) then
    raise exception 'Faqat tasdiqlangan kuryer tasdiqlash kodini kiritishi mumkin.';
  end if;

  v_normalized := pg_catalog.btrim(coalesce(p_code, ''));
  if v_normalized !~ '^[0-9]{4}$' then
    return pg_catalog.jsonb_build_object('success', false, 'message', '4 xonali kod noto‘g‘ri');
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can confirm delivery';
  end if;

  if v_order.requires_delivery_code is not true then
    raise exception 'Bu buyurtmada tasdiqlash kodi talab qilinmaydi.';
  end if;

  if v_order.status <> 'awaiting_confirmation'::public.order_status then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  end if;

  select * into v_code
    from public.delivery_codes
   where order_id = p_order_id
   for update;

  if not found
     or v_code.consumed_at is not null
     or v_code.expires_at <= pg_catalog.now()
     or v_code.attempts >= 5 then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
  end if;

  update public.delivery_codes
     set attempts = attempts + 1
   where order_id = p_order_id;

  if v_code.code_hash <> encode(extensions.digest(v_normalized, 'sha256'), 'hex') then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  end if;

  update public.delivery_codes
     set consumed_at = pg_catalog.now()
   where order_id = p_order_id;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'completed'::public.order_status,
    'Yetkazib berish qabul qiluvchi kodi bilan tasdiqlandi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    'Buyurtma yetkazildi',
    'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma yakunlandi.'
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', 'completed');
end;
$function$;

revoke all on function public.confirm_delivery_code(uuid, text) from public, anon;
grant execute on function public.confirm_delivery_code(uuid, text) to authenticated;
 then
    return pg_catalog.jsonb_build_object('success', false, 'message', '4 xonali kod noto‘g‘ri');
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma topilmadi');
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can confirm delivery';
  end if;

  if v_order.requires_delivery_code is not true then
    raise exception 'Bu buyurtmada tasdiqlash kodi talab qilinmaydi.';
  end if;

  if v_order.status <> 'awaiting_confirmation'::public.order_status then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Buyurtma tasdiqlash bosqichida emas');
  end if;

  select * into v_code
    from public.delivery_codes
   where order_id = p_order_id
   for update;

  if not found
     or v_code.consumed_at is not null
     or v_code.expires_at <= pg_catalog.now()
     or v_code.attempts >= 5 then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Kod muddati tugagan yoki urinishlar limiti oshgan');
  end if;

  update public.delivery_codes
     set attempts = attempts + 1
   where order_id = p_order_id;

  if v_code.code_hash <> encode(extensions.digest(v_normalized, 'sha256'), 'hex') then
    return pg_catalog.jsonb_build_object('success', false, 'message', 'Tasdiqlash kodi noto‘g‘ri');
  end if;

  update public.delivery_codes
     set consumed_at = pg_catalog.now()
   where order_id = p_order_id;

  update public.orders
     set status = 'completed'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'completed'::public.order_status,
    'Yetkazib berish qabul qiluvchi kodi bilan tasdiqlandi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    'Buyurtma yetkazildi',
    'Qabul qiluvchi tasdiqlash kodini kiritdi. Buyurtma yakunlandi.'
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', 'completed');
end;
$function$;

revoke all on function public.confirm_delivery_code(uuid, text) from public, anon;
grant execute on function public.confirm_delivery_code(uuid, text) to authenticated;
