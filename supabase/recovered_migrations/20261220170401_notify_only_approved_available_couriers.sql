-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220170401
-- recorded name: notify_only_approved_available_couriers
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.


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
  where (p.role = 'courier'::public.app_role or p.courier_enabled = true)
    and p.courier_review = 'approved'::public.courier_review_status
    and p.is_available = true
  on conflict (recipient_id, order_id, notification_type)
  do nothing;

  return new;
end;
$function$;

