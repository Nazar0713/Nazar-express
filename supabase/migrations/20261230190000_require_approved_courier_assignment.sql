-- Require an approved courier before an administrator can assign an order.
-- Test-branch only; this migration is not applied to any database.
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
   for update;

  if not found then
    raise exception 'Buyurtma topilmadi.';
  end if;

  v_previous_courier := v_order.courier_id;
  v_note := left(coalesce(nullif(trim(p_note), ''), 'Administrator action'), 300);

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

    -- Do not assign pending, rejected, disabled, or non-courier accounts.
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
      then 'Buyurtma administrator tomonidan bekor qilindi.'
      else 'Buyurtma muvaffaqiyatsiz deb belgilandi.'
    end
  );

  if v_previous_courier is not null then
    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (
      v_previous_courier, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
      case when p_action = 'cancel'
        then 'Buyurtma administrator tomonidan bekor qilindi.'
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
      'note', v_note
    )
  );

  return pg_catalog.jsonb_build_object('success', true, 'status', v_next_status);
end;
$function$;

revoke all on function public.admin_manage_order(uuid,text,uuid,text) from public, anon;
grant execute on function public.admin_manage_order(uuid,text,uuid,text) to authenticated;
