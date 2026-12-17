-- Nazar Express: grant the mobile app read access to service regions.
-- This does NOT disable Row Level Security and does NOT grant write access.
-- Run once in Supabase Dashboard > SQL Editor as the project owner.

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON TABLE public.service_regions TO anon, authenticated;
