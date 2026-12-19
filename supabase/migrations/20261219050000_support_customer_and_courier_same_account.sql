alter table public.profiles
  add column if not exists courier_enabled boolean not null default false;

update public.profiles
set courier_enabled = true
where role = 'courier'::public.app_role
  and courier_enabled = false;

create or replace function public.is_active_courier()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = off
as $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and (p.role = 'courier'::public.app_role or p.courier_enabled = true)
      and p.is_available = true
  );
$function$;

create or replace function public.register_as_courier(
  p_full_name text,
  p_phone text,
  p_city text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_was_enabled boolean;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if length(trim(coalesce(p_full_name, ''))) < 2 then
    raise exception 'Ism-familiyani kiriting';
  end if;
  if length(regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g')) < 9 then
    raise exception 'Telefon raqamini to‘g‘ri kiriting';
  end if;
  if length(trim(coalesce(p_city, ''))) < 2 then
    raise exception 'Shaharni kiriting';
  end if;

  select p.courier_enabled into v_was_enabled
  from public.profiles p
  where p.id = v_uid and p.role <> 'admin'::public.app_role
  for update;

  if not found then
    raise exception 'Profil topilmadi yoki bu amal uchun ruxsat yo‘q';
  end if;

  update public.profiles
  set courier_enabled = true,
      full_name = trim(p_full_name),
      phone = trim(p_phone),
      city = trim(p_city),
      courier_review = case
        when coalesce(v_was_enabled, false) then courier_review
        else 'pending'::public.courier_review_status
      end,
      is_available = case
        when coalesce(v_was_enabled, false) then is_available
        else false
      end,
      updated_at = pg_catalog.now()
  where id = v_uid;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'role', 'customer',
    'courier_enabled', true,
    'is_available', (select p.is_available from public.profiles p where p.id = v_uid),
    'review', (select p.courier_review::text from public.profiles p where p.id = v_uid)
  );
end;
$function$;

create or replace function public.set_courier_availability(p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  update public.profiles
  set is_available = coalesce(p_available, false),
      updated_at = pg_catalog.now()
  where id = v_uid
    and (role = 'courier'::public.app_role or courier_enabled = true);

  if not found then
    raise exception 'Avval kuryer sifatida ro‘yxatdan o‘ting';
  end if;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'is_available', coalesce(p_available, false)
  );
end;
$function$;

create or replace function public.notify_active_couriers_new_order()
returns trigger
language plpgsql
security definer
set search_path = ''
set row_security = off
as $function$
begin
  insert into public.notifications (
    recipient_id, order_id, notification_type, title, body
  )
  select
    p.id,
    new.id,
    'new_order',
    'Yangi buyurtma',
    'Yangi yetkazib berish buyurtmasi mavjud.'
  from public.profiles p
  where p.role = 'courier'::public.app_role
     or p.courier_enabled = true
  on conflict (recipient_id, order_id, notification_type)
  do nothing;

  return new;
end;
$function$;

revoke execute on function public.register_as_courier(text, text, text) from public, anon;
grant execute on function public.register_as_courier(text, text, text) to authenticated;
revoke execute on function public.set_courier_availability(boolean) from public, anon;
grant execute on function public.set_courier_availability(boolean) to authenticated;
