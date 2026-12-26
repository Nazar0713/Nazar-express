-- Enforce eligible courier assignment and preserve a staff member's prior app role.
-- Test branch only. Apply to an isolated test database after review.

begin;

alter table public.admin_memberships
  add column if not exists profile_role_before_staff public.app_role;

-- Keep same-account customer+courier profiles consistent with the app role gate.
-- A profile may remain role=customer while courier_enabled=true.
create or replace function public.is_approved_available_courier()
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
       and p.courier_review = 'approved'::public.courier_review_status
       and p.is_available = true
  );
$function$;

revoke all on function public.is_approved_available_courier() from public, anon;
grant execute on function public.is_approved_available_courier() to authenticated;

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
  v_note := left(coalesce(nullif(trim(p_note),''),'Administrator action'),300);

  if p_action = 'assign' then
    if p_courier_id is null then
      raise exception 'Kuryer tanlanishi shart.';
    end if;
    if v_order.status not in ('pending'::public.order_status,'assigned'::public.order_status) then
      raise exception 'Kuryer faqat olib ketishdan oldin biriktiriladi.';
    end if;

    if not exists (
      select 1
        from public.profiles p
       where p.id = p_courier_id
         and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
         and p.courier_review = 'approved'::public.courier_review_status
         and p.is_available = true
    ) then
      raise exception 'Kuryer tasdiqlangan va faol bo‘lishi kerak.';
    end if;

    update public.orders
       set courier_id = p_courier_id,
           status = 'assigned'::public.order_status,
           updated_at = pg_catalog.now()
     where id = p_order_id;

    insert into public.order_events(order_id,actor_id,status,note)
    values(p_order_id,(select auth.uid()),'assigned'::public.order_status,v_note);

    if v_previous_courier is distinct from p_courier_id then
      insert into public.notifications(recipient_id,order_id,notification_type,title,body)
      values(p_courier_id,p_order_id,'order_assigned','Buyurtma biriktirildi','Administrator Sizga buyurtma biriktirdi.');
      if v_previous_courier is not null then
        insert into public.notifications(recipient_id,order_id,notification_type,title,body)
        values(v_previous_courier,p_order_id,'order_reassigned','Buyurtma boshqa kuryerga berildi','Buyurtma boshqa kuryerga biriktirildi.');
      end if;
    end if;

    insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
    values((select auth.uid()),'order_assign',p_courier_id,
      pg_catalog.jsonb_build_object('order_id',p_order_id,'previous_courier_id',v_previous_courier,'note',v_note));

    return pg_catalog.jsonb_build_object('success',true,'status','assigned','courier_id',p_courier_id);
  end if;

  if v_order.status in ('completed'::public.order_status,'cancelled'::public.order_status,'failed'::public.order_status) then
    raise exception 'Yakunlangan buyurtma holatini o‘zgartirib bo‘lmaydi.';
  end if;

  if p_action = 'cancel' then
    v_next_status := 'cancelled'::public.order_status;
  else
    v_next_status := 'failed'::public.order_status;
  end if;

  update public.orders set status = v_next_status, updated_at = pg_catalog.now()
   where id = p_order_id;

  insert into public.order_events(order_id,actor_id,status,note)
  values(p_order_id,(select auth.uid()),v_next_status,v_note);

  insert into public.notifications(recipient_id,order_id,notification_type,title,body)
  values(v_order.customer_id,p_order_id,'order_status','Buyurtma holati yangilandi',
    case when p_action='cancel' then 'Buyurtma administrator tomonidan bekor qilindi.' else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end);

  if v_previous_courier is not null then
    insert into public.notifications(recipient_id,order_id,notification_type,title,body)
    values(v_previous_courier,p_order_id,'order_status','Buyurtma holati yangilandi',
      case when p_action='cancel' then 'Buyurtma administrator tomonidan bekor qilindi.' else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end);
  end if;

  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values((select auth.uid()),'order_'||p_action,v_order.customer_id,
    pg_catalog.jsonb_build_object('order_id',p_order_id,'previous_status',v_order.status,'new_status',v_next_status,'courier_id',v_previous_courier,'note',v_note));

  return pg_catalog.jsonb_build_object('success',true,'status',v_next_status);
end;
$function$;

revoke all on function public.admin_manage_order(uuid,text,uuid,text) from public,anon;
grant execute on function public.admin_manage_order(uuid,text,uuid,text) to authenticated;

create or replace function public.super_admin_manage_staff(
  p_user_id uuid,
  p_staff_role text,
  p_is_active boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_old_staff_role text;
  v_profile_role public.app_role;
  v_role_before_staff public.app_role;
begin
  if (select auth.uid()) is null or not public.is_super_admin() then
    raise exception 'Faqat Super Admin bu amalni bajarishi mumkin.';
  end if;
  if p_user_id is null or p_user_id = (select auth.uid()) then
    raise exception 'O‘z akkauntingizni bu funksiya orqali o‘zgartira olmaysiz.';
  end if;
  if p_staff_role is null or p_staff_role not in ('admin','operator','supervisor') then
    raise exception 'Lavozim noto‘g‘ri.';
  end if;
  if p_is_active is null then
    raise exception 'Faollik holati ko‘rsatilishi kerak.';
  end if;

  select p.role into v_profile_role
    from public.profiles p
   where p.id = p_user_id
   for update;
  if not found then
    raise exception 'Foydalanuvchi profili topilmadi.';
  end if;

  select m.staff_role, m.profile_role_before_staff
    into v_old_staff_role, v_role_before_staff
    from public.admin_memberships m
   where m.user_id = p_user_id
   for update;

  if v_old_staff_role = 'super_admin' then
    raise exception 'Super Admin akkauntini o‘zgartirish mumkin emas.';
  end if;

  -- Existing legacy staff profiles may already have role=admin, so their
  -- former role cannot be inferred. Preserve it rather than guessing.
  if v_role_before_staff is null and v_old_staff_role is null
     and v_profile_role <> 'admin'::public.app_role then
    v_role_before_staff := v_profile_role;
  end if;

  insert into public.admin_memberships as existing_membership(
    user_id,staff_role,is_active,created_by,updated_at,profile_role_before_staff
  )
  values(
    p_user_id,p_staff_role,p_is_active,(select auth.uid()),pg_catalog.now(),v_role_before_staff
  )
  on conflict(user_id) do update
    set staff_role = excluded.staff_role,
        is_active = excluded.is_active,
        updated_at = pg_catalog.now(),
        profile_role_before_staff = coalesce(
          existing_membership.profile_role_before_staff,
          excluded.profile_role_before_staff
        );

  if p_is_active then
    update public.profiles set role = 'admin'::public.app_role where id = p_user_id;
  elsif v_role_before_staff is not null then
    update public.profiles set role = v_role_before_staff where id = p_user_id;
  end if;

  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values(
    (select auth.uid()),
    'staff_upsert',
    p_user_id,
    pg_catalog.jsonb_build_object(
      'role',p_staff_role,
      'active',p_is_active,
      'previous_staff_role',v_old_staff_role,
      'restored_profile_role',case when not p_is_active then v_role_before_staff::text else null end
    )
  );

  return pg_catalog.jsonb_build_object('success',true,'staff_role',p_staff_role,'is_active',p_is_active);
end;
$function$;

revoke all on function public.super_admin_manage_staff(uuid,text,boolean) from public,anon;
grant execute on function public.super_admin_manage_staff(uuid,text,boolean) to authenticated;

commit;
