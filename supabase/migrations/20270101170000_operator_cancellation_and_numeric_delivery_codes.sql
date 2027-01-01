-- Operator cancellation requires a recorded reason.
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

-- Fail safely if the active code RPCs do not implement four numeric digits.
do $check$
declare
  v_request_def text;
  v_confirm_def text;
begin
  select pg_catalog.pg_get_functiondef(
    'public.request_delivery_confirmation(uuid)'::regprocedure
  ) into v_request_def;
  select pg_catalog.pg_get_functiondef(
    'public.confirm_delivery_code(uuid,text)'::regprocedure
  ) into v_confirm_def;

  if pg_catalog.position('lpad' in v_request_def) = 0
     or pg_catalog.position('^[0-9]{4}$' in v_confirm_def) = 0 then
    raise exception 'Delivery confirmation RPCs must issue and accept exactly four numeric digits.';
  end if;
end;
$check$;
