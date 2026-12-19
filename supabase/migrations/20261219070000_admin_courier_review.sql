-- Admin-only courier review action.
create or replace function public.admin_set_courier_review(
  p_profile_id uuid,
  p_review public.courier_review_status
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Administrator access required';
  end if;

  if p_review not in (
    'pending'::public.courier_review_status,
    'approved'::public.courier_review_status,
    'rejected'::public.courier_review_status
  ) then
    raise exception 'Invalid courier review status';
  end if;

  update public.profiles
     set courier_review = p_review,
         is_available = case when p_review = 'rejected'::public.courier_review_status then false else is_available end,
         updated_at = now()
   where id = p_profile_id
     and (role = 'courier'::public.app_role or courier_enabled = true);

  if not found then
    raise exception 'Courier profile not found';
  end if;

  return jsonb_build_object('success', true, 'review', p_review);
end;
$$;

revoke all on function public.admin_set_courier_review(uuid, public.courier_review_status) from public, anon;
grant execute on function public.admin_set_courier_review(uuid, public.courier_review_status) to authenticated;
