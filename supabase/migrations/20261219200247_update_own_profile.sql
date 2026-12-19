create or replace function public.update_my_profile(
  p_full_name text,
  p_phone text default null,
  p_city text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_name text := trim(coalesce(p_full_name, ''));
  v_phone text := nullif(trim(coalesce(p_phone, '')), '');
  v_city text := nullif(trim(coalesce(p_city, '')), '');
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if pg_catalog.length(v_name) < 2 or pg_catalog.length(v_name) > 100 then
    raise exception 'Full name must be between 2 and 100 characters';
  end if;
  if v_phone is not null and pg_catalog.length(v_phone) not between 7 and 25 then
    raise exception 'Phone number must be between 7 and 25 characters';
  end if;
  if v_city is not null and pg_catalog.length(v_city) not between 2 and 100 then
    raise exception 'City must be between 2 and 100 characters';
  end if;
  update public.profiles
     set full_name = v_name, phone = v_phone, city = v_city
   where id = auth.uid();
  if not found then raise exception 'Profile not found'; end if;
  return pg_catalog.jsonb_build_object('success', true);
end;
$function$;
revoke all on function public.update_my_profile(text, text, text) from public, anon;
grant execute on function public.update_my_profile(text, text, text) to authenticated;
