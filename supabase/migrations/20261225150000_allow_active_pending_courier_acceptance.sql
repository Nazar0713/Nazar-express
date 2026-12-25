-- Align courier order acceptance with the approved product rule:
-- active pending couriers may accept and deliver orders; rejected couriers may not.
-- Admin-assigned orders remain restricted to approved couriers in admin_manage_order.

create or replace function public.accept_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order_id uuid;
  v_courier_id uuid;
  v_customer_id uuid;
  v_status public.order_status;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.is_available = true
      and p.courier_review in (
        'pending'::public.courier_review_status,
        'approved'::public.courier_review_status
      )
  ) then
    raise exception 'Buyurtmani faqat faol, rad etilmagan kuryer qabul qilishi mumkin.';
  end if;

  update public.orders
     set courier_id = (select auth.uid()),
         status = 'assigned'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id
     and status = 'pending'::public.order_status
     and courier_id is null
     and deleted_at is null
  returning id, courier_id, customer_id, status
       into v_order_id, v_courier_id, v_customer_id, v_status;

  if not found then
    return pg_catalog.jsonb_build_object(
      'success', false,
      'message', 'Order is no longer available'
    );
  end if;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    v_order_id,
    (select auth.uid()),
    v_status,
    'Faol kuryer buyurtmani qabul qildi'
  );

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_customer_id,
    v_order_id,
    'order_status',
    'Kuryer biriktirildi',
    'Buyurtmangizni kuryer qabul qildi va yetkazishga tayyorlanmoqda.'
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'order_id', v_order_id,
    'courier_id', v_courier_id,
    'status', v_status
  );
end;
$function$;

create or replace function public.advance_delivery_status(
  p_order_id uuid,
  p_next_status public.order_status
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
  v_effective_status public.order_status := p_next_status;
  v_note text;
  v_notification text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  -- Approval is not required for an active pending courier who accepted
  -- the order. Rejected or non-courier profiles cannot progress deliveries.
  if not exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.courier_review in (
        'pending'::public.courier_review_status,
        'approved'::public.courier_review_status
      )
  ) then
    raise exception 'Faqat ro‘yxatdan o‘tgan va rad etilmagan kuryer buyurtma holatini yangilashi mumkin.';
  end if;

  if p_next_status is null or p_next_status not in (
    'picked_up'::public.order_status,
    'in_transit'::public.order_status,
    'completed'::public.order_status,
    'awaiting_confirmation'::public.order_status
  ) then
    raise exception 'Invalid delivery status transition';
  end if;

  -- Backward compatibility: older app builds request awaiting_confirmation
  -- as the delivered action. In no-code mode, complete directly.
  if p_next_status = 'awaiting_confirmation'::public.order_status then
    v_effective_status := 'completed'::public.order_status;
  end if;

  select * into v_order
    from public.orders
   where id = p_order_id
     and deleted_at is null
   for update;

  if not found then
    raise exception 'Order not found or deleted';
  end if;

  if v_order.courier_id is distinct from (select auth.uid()) then
    raise exception 'Only the assigned courier can update this order';
  end if;

  if not (
    (v_order.status = 'assigned'::public.order_status and v_effective_status = 'picked_up'::public.order_status)
    or (v_order.status = 'picked_up'::public.order_status and v_effective_status = 'in_transit'::public.order_status)
    or (v_order.status = 'in_transit'::public.order_status and v_effective_status = 'completed'::public.order_status)
    or (v_order.status = 'awaiting_confirmation'::public.order_status and v_effective_status = 'completed'::public.order_status)
  ) then
    raise exception 'This status transition is not allowed';
  end if;

  if v_effective_status = 'completed'::public.order_status then
    v_note := 'Buyurtma kuryer tomonidan tasdiqlash kodisiz yakunlandi.';
    v_notification := 'Buyurtmangiz kuryer tomonidan yetkazilgan deb belgilandi.';
  elsif v_effective_status = 'picked_up'::public.order_status then
    v_note := 'Kuryer jo‘natmani olib ketdi';
    v_notification := 'Kuryer jo‘natmangizni olib ketdi.';
  else
    v_note := 'Jo‘natma manzilga qarab yo‘lda';
    v_notification := 'Jo‘natmangiz manzilga qarab yo‘lda.';
  end if;

  update public.orders
     set status = v_effective_status,
         updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), v_effective_status, v_note);

  insert into public.notifications(
    recipient_id, order_id, notification_type, title, body
  )
  values (
    v_order.customer_id,
    p_order_id,
    'order_status',
    case when v_effective_status = 'completed'::public.order_status
      then 'Buyurtma yetkazildi' else 'Buyurtma holati yangilandi' end,
    v_notification
  );

  return pg_catalog.jsonb_build_object(
    'success', true,
    'status', v_effective_status
  );
end;
$function$;


-- The open-order RLS helper must exclude rejected couriers while allowing
-- active couriers whose review is pending or approved.
create or replace function public.is_active_courier()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = 'off'
as $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.is_available = true
      and p.courier_review in (
        'pending'::public.courier_review_status,
        'approved'::public.courier_review_status
      )
  );
$function$;

-- A rejected courier cannot turn availability back on from the client.
create or replace function public.set_courier_availability(p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if p_available is null then
    raise exception 'Availability value is required';
  end if;

  update public.profiles
     set is_available = p_available,
         updated_at = pg_catalog.now()
   where id = v_uid
     and (role = 'courier'::public.app_role or courier_enabled = true)
     and (
       p_available = false
       or courier_review is distinct from 'rejected'::public.courier_review_status
     );

  if not found then
    raise exception 'Kuryer sifatida ro‘yxatdan o‘ting yoki rad etilgan holatni administrator bilan hal qiling.';
  end if;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'is_available', p_available
  );
end;
$function$;


-- Admin availability control must follow the same pending/approved rule.
-- Rejected couriers can only be switched OFF, never activated.
create or replace function public.admin_set_courier_availability(
  p_profile_id uuid,
  p_available boolean,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_review public.courier_review_status;
  v_previous boolean;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Faqat Administrator yoki Super Admin kuryer faolligini boshqarishi mumkin.';
  end if;
  if p_profile_id is null or p_available is null then
    raise exception 'Kuryer va faollik holati ko‘rsatilishi shart.';
  end if;

  select courier_review, is_available into v_review, v_previous
    from public.profiles
   where id = p_profile_id
     and (role = 'courier'::public.app_role or courier_enabled = true)
   for update;

  if not found then
    raise exception 'Kuryer profili topilmadi.';
  end if;

  if p_available = true and v_review not in (
    'pending'::public.courier_review_status,
    'approved'::public.courier_review_status
  ) then
    raise exception 'Rad etilgan kuryerni faollashtirish mumkin emas.';
  end if;

  update public.profiles
     set is_available = p_available,
         updated_at = pg_catalog.now()
   where id = p_profile_id;

  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values (
    (select auth.uid()),
    'courier_availability',
    p_profile_id,
    pg_catalog.jsonb_build_object(
      'previous_available', v_previous,
      'new_available', p_available,
      'review', v_review,
      'note', pg_catalog.left(coalesce(p_note, ''), 300)
    )
  );

  return pg_catalog.jsonb_build_object('success', true, 'is_available', p_available);
end;
$function$;
