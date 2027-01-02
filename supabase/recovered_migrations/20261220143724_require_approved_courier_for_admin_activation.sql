-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220143724
-- recorded name: require_approved_courier_for_admin_activation
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

create or replace function public.admin_set_courier_availability(
  p_profile_id uuid,
  p_available boolean,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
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
  where id=p_profile_id and (role='courier'::public.app_role or courier_enabled=true)
  for update;

  if not found then raise exception 'Kuryer profili topilmadi.'; end if;
  if p_available=true and v_review is distinct from 'approved'::public.courier_review_status then
    raise exception 'Faqat administrator tasdiqlagan kuryerni faollashtirish mumkin.';
  end if;

  update public.profiles set is_available=p_available, updated_at=pg_catalog.now()
  where id=p_profile_id;

  insert into public.admin_audit_logs(actor_id,action,target_user_id,details)
  values((select auth.uid()),'courier_availability',p_profile_id,
    pg_catalog.jsonb_build_object('previous_available',v_previous,'new_available',p_available,'review',v_review,'note',left(coalesce(p_note,''),300)));

  return pg_catalog.jsonb_build_object('success',true,'is_available',p_available);
end;
$function$;
