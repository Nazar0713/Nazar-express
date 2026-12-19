-- Enforce least-privilege staff permissions and record privileged changes.
create or replace function public.has_staff_role(p_allowed_roles text[])
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admin_memberships m
    where m.user_id = (select auth.uid())
      and m.is_active = true
      and m.staff_role = any(coalesce(p_allowed_roles, array[]::text[]))
  );
$$;
revoke all on function public.has_staff_role(text[]) from public, anon;
grant execute on function public.has_staff_role(text[]) to authenticated;

create or replace function public.is_admin()
returns boolean language sql stable security definer
set search_path = ''
as $$ select public.has_staff_role(array['super_admin','admin','operator','supervisor']::text[]); $$;
revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

create or replace function public.admin_manage_order(p_order_id uuid, p_action text, p_courier_id uuid default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
  v_previous_courier uuid;
  v_next_status public.order_status;
  v_note text;
begin
  if (select auth.uid()) is null or not public.has_staff_role(array['super_admin','admin','operator']::text[]) then
    raise exception 'Bu amal uchun vakolat yetarli emas.';
  end if;
  if p_action is null or p_action not in ('assign','cancel','fail') then
    raise exception 'Buyurtma amali noto‘g‘ri.';
  end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Buyurtma topilmadi.'; end if;
  v_previous_courier := v_order.courier_id;
  v_note := left(coalesce(nullif(trim(p_note), ''), 'Administrator action'), 300);

  if p_action = 'assign' then
    if p_courier_id is null then raise exception 'Kuryer tanlanishi shart.'; end if;
    if v_order.status not in ('pending'::public.order_status, 'assigned'::public.order_status) then
      raise exception 'Kuryer faqat olib ketishdan oldin biriktiriladi.';
    end if;
    if not exists (select 1 from public.profiles p where p.id = p_courier_id
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)) then
      raise exception 'Kuryer profili topilmadi.';
    end if;
    update public.orders set courier_id = p_courier_id, status = 'assigned'::public.order_status, updated_at = pg_catalog.now()
    where id = p_order_id;
    insert into public.order_events(order_id, actor_id, status, note)
    values (p_order_id, (select auth.uid()), 'assigned'::public.order_status, v_note);
    if v_previous_courier is distinct from p_courier_id then
      insert into public.notifications(recipient_id, order_id, notification_type, title, body)
      values (p_courier_id, p_order_id, 'order_assigned', 'Buyurtma biriktirildi', 'Administrator Sizga buyurtma biriktirdi.');
      if v_previous_courier is not null then
        insert into public.notifications(recipient_id, order_id, notification_type, title, body)
        values (v_previous_courier, p_order_id, 'order_reassigned', 'Buyurtma boshqa kuryerga berildi', 'Buyurtma boshqa kuryerga biriktirildi.');
      end if;
    end if;
    insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
    values ((select auth.uid()), 'order_assign', p_courier_id,
      pg_catalog.jsonb_build_object('order_id', p_order_id, 'previous_courier_id', v_previous_courier, 'note', v_note));
    return pg_catalog.jsonb_build_object('success', true, 'status', 'assigned', 'courier_id', p_courier_id);
  end if;

  if v_order.status in ('completed'::public.order_status, 'cancelled'::public.order_status, 'failed'::public.order_status) then
    raise exception 'Yakunlangan buyurtma holatini o‘zgartirib bo‘lmaydi.';
  end if;
  if p_action = 'cancel' then v_next_status := 'cancelled'::public.order_status;
  else v_next_status := 'failed'::public.order_status; end if;
  update public.orders set status = v_next_status, updated_at = pg_catalog.now() where id = p_order_id;
  insert into public.order_events(order_id, actor_id, status, note)
  values (p_order_id, (select auth.uid()), v_next_status, v_note);
  insert into public.notifications(recipient_id, order_id, notification_type, title, body)
  values (v_order.customer_id, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
    case when p_action = 'cancel' then 'Buyurtma administrator tomonidan bekor qilindi.' else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end);
  if v_previous_courier is not null then
    insert into public.notifications(recipient_id, order_id, notification_type, title, body)
    values (v_previous_courier, p_order_id, 'order_status', 'Buyurtma holati yangilandi',
      case when p_action = 'cancel' then 'Buyurtma administrator tomonidan bekor qilindi.' else 'Buyurtma muvaffaqiyatsiz deb belgilandi.' end);
  end if;
  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values ((select auth.uid()), 'order_' || p_action, v_order.customer_id,
    pg_catalog.jsonb_build_object('order_id', p_order_id, 'previous_status', v_order.status, 'new_status', v_next_status, 'courier_id', v_previous_courier, 'note', v_note));
  return pg_catalog.jsonb_build_object('success', true, 'status', v_next_status);
end;
$$;
revoke all on function public.admin_manage_order(uuid,text,uuid,text) from public, anon;
grant execute on function public.admin_manage_order(uuid,text,uuid,text) to authenticated;

create or replace function public.admin_set_courier_review(p_profile_id uuid, p_review public.courier_review_status)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_previous_review public.courier_review_status;
begin
  if (select auth.uid()) is null or not public.has_staff_role(array['super_admin','admin']::text[]) then
    raise exception 'Kuryerni tekshirish uchun Administrator yoki Super Admin vakolati kerak.';
  end if;
  if p_profile_id is null or p_review is null or p_review not in
    ('pending'::public.courier_review_status,'approved'::public.courier_review_status,'rejected'::public.courier_review_status) then
    raise exception 'Kuryer tekshiruvi holati noto‘g‘ri.';
  end if;
  select courier_review into v_previous_review from public.profiles
  where id = p_profile_id and (role = 'courier'::public.app_role or courier_enabled = true) for update;
  if not found then raise exception 'Kuryer profili topilmadi.'; end if;
  update public.profiles set courier_review = p_review,
    is_available = case when p_review = 'rejected'::public.courier_review_status then false else is_available end,
    updated_at = pg_catalog.now() where id = p_profile_id;
  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values ((select auth.uid()), 'courier_review', p_profile_id,
    pg_catalog.jsonb_build_object('previous_review', v_previous_review, 'new_review', p_review));
  return pg_catalog.jsonb_build_object('success', true, 'review', p_review);
end;
$$;
revoke all on function public.admin_set_courier_review(uuid,public.courier_review_status) from public, anon;
grant execute on function public.admin_set_courier_review(uuid,public.courier_review_status) to authenticated;

drop policy if exists service_regions_admin_insert on public.service_regions;
drop policy if exists service_regions_admin_update on public.service_regions;
drop policy if exists service_regions_admin_delete on public.service_regions;
create policy service_regions_admin_insert on public.service_regions for insert to authenticated
with check (public.has_staff_role(array['super_admin','admin']::text[]));
create policy service_regions_admin_update on public.service_regions for update to authenticated
using (public.has_staff_role(array['super_admin','admin']::text[]))
with check (public.has_staff_role(array['super_admin','admin']::text[]));
create policy service_regions_admin_delete on public.service_regions for delete to authenticated
using (public.has_staff_role(array['super_admin','admin']::text[]));

drop policy if exists tariffs_admin_insert on public.tariffs;
drop policy if exists tariffs_admin_update on public.tariffs;
drop policy if exists tariffs_admin_delete on public.tariffs;
create policy tariffs_admin_insert on public.tariffs for insert to authenticated
with check (public.has_staff_role(array['super_admin','admin']::text[]));
create policy tariffs_admin_update on public.tariffs for update to authenticated
using (public.has_staff_role(array['super_admin','admin']::text[]))
with check (public.has_staff_role(array['super_admin','admin']::text[]));
create policy tariffs_admin_delete on public.tariffs for delete to authenticated
using (public.has_staff_role(array['super_admin','admin']::text[]));

create or replace function public.audit_admin_catalog_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_old jsonb; v_new jsonb;
begin
  if (select auth.uid()) is null then raise exception 'Authenticated actor required for catalog changes.'; end if;
  if tg_op in ('UPDATE','DELETE') then v_old := pg_catalog.to_jsonb(old); end if;
  if tg_op in ('INSERT','UPDATE') then v_new := pg_catalog.to_jsonb(new); end if;
  insert into public.admin_audit_logs(actor_id, action, target_user_id, details)
  values ((select auth.uid()), 'catalog_' || tg_table_name || '_' || lower(tg_op), null,
    pg_catalog.jsonb_build_object('old', v_old, 'new', v_new));
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function public.audit_admin_catalog_change() from public, anon, authenticated;
drop trigger if exists service_regions_admin_audit on public.service_regions;
create trigger service_regions_admin_audit after insert or update or delete on public.service_regions
for each row execute function public.audit_admin_catalog_change();
drop trigger if exists tariffs_admin_audit on public.tariffs;
create trigger tariffs_admin_audit after insert or update or delete on public.tariffs
for each row execute function public.audit_admin_catalog_change();
