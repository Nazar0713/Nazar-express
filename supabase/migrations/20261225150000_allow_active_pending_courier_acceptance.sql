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


-- Prevent hidden (soft-deleted) orders from being changed through customer/admin RPCs.
-- This complements the deleted_at guards in accept_order and advance_delivery_status.
create or replace function public.customer_cancel_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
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
    raise exception 'Order not found or deleted';
  end if;

  if v_order.customer_id is distinct from (select auth.uid()) then
    raise exception 'Only the customer who created the order can cancel it';
  end if;

  if v_order.status not in (
    'pending'::public.order_status,
    'assigned'::public.order_status
  ) then
    raise exception 'Order can only be cancelled before courier pickup';
  end if;

  update public.orders
     set status = 'cancelled'::public.order_status,
         updated_at = pg_catalog.now()
   where id = p_order_id
     and deleted_at is null;

  if not found then
    raise exception 'Order not found or deleted';
  end if;

  insert into public.order_events(order_id, actor_id, status, note)
  values (
    p_order_id,
    (select auth.uid()),
    'cancelled'::public.order_status,
    'Buyurtma mijoz tomonidan bekor qilindi'
  );

  if v_order.courier_id is not null then
    insert into public.notifications(
      recipient_id, order_id, notification_type, title, body
    )
    values (
      v_order.courier_id,
      p_order_id,
      'order_status',
      'Buyurtma bekor qilindi',
      'Mijoz buyurtmani kuryer jo‘natmani olib ketishidan oldin bekor qildi.'
    );
  end if;

  return pg_catalog.jsonb_build_object('success', true, 'status', 'cancelled');
end;
$function$;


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
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(array['super_admin','admin','operator']::text[]) then
    raise exception 'Bu amal uchun vakolat yetarli emas.';
  end if;

  if p_action is null or p_action not in ('assign','cancel','fail') then
    raise exception 'Buyurtma amali noto‘g‘ri.';
  end if;

  if p_action in ('cancel','fail')
     and not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Operator buyurtmani faqat kuryerga biriktirishi mumkin.';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
    and deleted_at is null
  for update;

  if not found then
    raise exception 'Buyurtma topilmadi yoki o‘chirilgan.';
  end if;

  v_previous_courier := v_order.courier_id;
  v_note := pg_catalog.left(
    coalesce(nullif(pg_catalog.btrim(p_note),''),'Administrator action'),
    300
  );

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
      select 1 from public.profiles p
      where p.id = p_courier_id
        and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
        and p.courier_review = 'approved'::public.courier_review_status
    ) then
      raise exception 'Faqat administrator tasdiqlagan kuryerga buyurtma biriktirish mumkin.';
    end if;

    update public.orders
       set courier_id = p_courier_id,
           status = 'assigned'::public.order_status,
           updated_at = pg_catalog.now()
     where id = p_order_id
       and deleted_at is null;

    if not found then
      raise exception 'Buyurtma topilmadi yoki o‘chirilgan.';
    end if;

    insert into public.order_events(order_id,actor_id,status,note)
    values (p_order_id,(select auth.uid()),'assigned'::public.order_status,v_note);

    if v_previous_courier is distinct from p_courier_id then
      insert into public.notifications(recipient_id,order_id,notification_type,title,body)
      values (p_courier_id,p_order_id,'order_assigned','Buyurtma biriktirildi','Administrator Sizga buyurtma biriktirdi.');
      if v_previous_courier is not null then
        insert into public.notifications(recipient_id,order_id,notification_type,title,body)
        values (v_previous_courier,p_order_id,'order_reassigned','Buyurtma boshqa kuryerga berildi','Buyurtma boshqa kuryerga biriktirildi.');
      end if;
    end if;

    insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
    values (
      (select auth.uid()),
      'order_assign',
      p_courier_id,
      pg_catalog.jsonb_build_object(
        'order_id',p_order_id,
        'previous_courier_id',v_previous_courier,
        'note',v_note
      )
    );

    return pg_catalog.jsonb_build_object(
      'success',true,'status','assigned','courier_id',p_courier_id
    );
  end if;

  if v_order.status in (
    'completed'::public.order_status,
    'cancelled'::public.order_status,
    'failed'::public.order_status
  ) then
    raise exception 'Yakunlangan buyurtma holatini o‘zgartirib bo‘lmaydi.';
  end if;

  if p_action = 'cancel' then
    v_next_status := 'cancelled'::public.order_status;
  else
    v_next_status := 'failed'::public.order_status;
  end if;

  update public.orders
     set status = v_next_status,
         updated_at = pg_catalog.now()
   where id = p_order_id
     and deleted_at is null;

  if not found then
    raise exception 'Buyurtma topilmadi yoki o‘chirilgan.';
  end if;

  insert into public.order_events(order_id,actor_id,status,note)
  values (p_order_id,(select auth.uid()),v_next_status,v_note);

  insert into public.notifications(recipient_id,order_id,notification_type,title,body)
  values (
    v_order.customer_id,p_order_id,'order_status','Buyurtma holati yangilandi',
    case when p_action='cancel'
      then 'Buyurtma administrator tomonidan bekor qilindi.'
      else 'Buyurtma muvaffaqiyatsiz deb belgilandi.'
    end
  );

  if v_previous_courier is not null then
    insert into public.notifications(recipient_id,order_id,notification_type,title,body)
    values (
      v_previous_courier,p_order_id,'order_status','Buyurtma holati yangilandi',
      case when p_action='cancel'
        then 'Buyurtma administrator tomonidan bekor qilindi.'
        else 'Buyurtma muvaffaqiyatsiz deb belgilandi.'
      end
    );
  end if;

  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values (
    (select auth.uid()),
    'order_'||p_action,
    v_order.customer_id,
    pg_catalog.jsonb_build_object(
      'order_id',p_order_id,
      'previous_status',v_order.status,
      'new_status',v_next_status,
      'courier_id',v_previous_courier,
      'note',v_note
    )
  );

  return pg_catalog.jsonb_build_object('success',true,'status',v_next_status);
end;
$function$;


-- Keep deleted order history out of live dashboard counts.
create or replace function public.admin_dashboard_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_summary jsonb;
begin
  if (select auth.uid()) is null
     or not public.has_staff_role(
       array['super_admin','admin','operator','supervisor']::text[]
     ) then
    raise exception 'Administrator access required';
  end if;

  select pg_catalog.jsonb_build_object(
    'total_couriers', (
      select count(*) from public.profiles p
      where p.role='courier'::public.app_role or p.courier_enabled=true
    ),
    'available_couriers', (
      select count(*) from public.profiles p
      where (p.role='courier'::public.app_role or p.courier_enabled=true)
        and p.is_available=true
    ),
    'pending_couriers', (
      select count(*) from public.profiles p
      where (p.role='courier'::public.app_role or p.courier_enabled=true)
        and p.courier_review='pending'::public.courier_review_status
    ),
    'total_orders', (
      select count(*) from public.orders o where o.deleted_at is null
    ),
    'new_orders', (
      select count(*) from public.orders o
      where o.deleted_at is null and o.status='pending'::public.order_status
    ),
    'active_orders', (
      select count(*) from public.orders o
      where o.deleted_at is null
        and o.status not in (
          'completed'::public.order_status,
          'cancelled'::public.order_status,
          'failed'::public.order_status
        )
    ),
    'completed_orders', (
      select count(*) from public.orders o
      where o.deleted_at is null
        and o.status='completed'::public.order_status
    ),
    -- These are order-price totals, not verified cash receipts.
    'completed_order_value_uzs', (
      select coalesce(sum(o.price_uzs), 0)::bigint
      from public.orders o
      where o.deleted_at is null
        and o.status='completed'::public.order_status
    ),
    'today_completed_order_value_uzs', (
      select coalesce(sum(o.price_uzs), 0)::bigint
      from public.orders o
      where o.deleted_at is null
        and o.status='completed'::public.order_status
        and o.updated_at >= pg_catalog.date_trunc('day', pg_catalog.now())
    ),
    'month_completed_order_value_uzs', (
      select coalesce(sum(o.price_uzs), 0)::bigint
      from public.orders o
      where o.deleted_at is null
        and o.status='completed'::public.order_status
        and o.updated_at >= pg_catalog.date_trunc('month', pg_catalog.now())
    )
  ) into v_summary;

  return v_summary;
end;
$function$;


-- Harden future public-schema objects created by the migration owner.
-- Existing tables/functions are not changed by ALTER DEFAULT PRIVILEGES.
-- Each future API object must receive only the explicit grants it needs.
alter default privileges for role postgres in schema public
  revoke all on tables from public, anon, authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from public, anon, authenticated;
alter default privileges for role postgres in schema public
  revoke execute on functions from public, anon, authenticated;

-- Service-region catalogue is available only after sign-in; the existing anon
-- SELECT grant had no matching anon RLS policy and served no valid use case.
revoke all on table public.service_regions from anon;

-- Index the completion timestamp for dashboard period totals.
create index if not exists orders_completed_updated_at_idx
  on public.orders (updated_at desc)
  where deleted_at is null
    and status = 'completed'::public.order_status;
