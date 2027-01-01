-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations.statements[1]
-- Version: 20270101103302
-- Name: priced_orders
-- Recovery archive only. Do not apply blindly.

create or replace function public.create_priced_order(
  p_tariff_id text, p_pickup_address text, p_destination_address text,
  p_parcel_description text, p_sender_name text, p_sender_phone text,
  p_recipient_name text, p_recipient_phone text, p_weight_grams integer default null
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  t public.tariffs%rowtype;
  r jsonb;
  v_price bigint;
begin
  select * into t from public.tariffs where id::text = p_tariff_id and is_active;
  if not found then raise exception 'Tarif topilmadi'; end if;
  r := public.create_order(p_pickup_address, p_destination_address, p_parcel_description,
    p_sender_name, p_sender_phone, p_recipient_name, p_recipient_phone, p_weight_grams);
  v_price := t.base_price_uzs
    + ceil(greatest(coalesce(p_weight_grams, 0) - coalesce(t.included_weight_grams, 1000), 0) / 1000.0)
    * coalesce(t.extra_kg_price_uzs, 0);
  update public.orders set price_uzs = v_price where id = (r->>'order_id')::uuid;
  return r || pg_catalog.jsonb_build_object('price_uzs', v_price);
end $$;
revoke all on function public.create_priced_order(text,text,text,text,text,text,text,text,integer) from public, anon;
grant execute on function public.create_priced_order(text,text,text,text,text,text,text,text,integer) to authenticated;