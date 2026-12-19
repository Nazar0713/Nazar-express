-- Retain the existing active-only catalog read policies.
drop policy if exists service_regions_public_read on public.service_regions;
drop policy if exists tariffs_authenticated_read on public.tariffs;
