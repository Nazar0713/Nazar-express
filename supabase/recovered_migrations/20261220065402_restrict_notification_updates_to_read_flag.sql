-- RECOVERED EXACTLY from Production supabase_migrations.schema_migrations
-- version: 20261220065402
-- recorded name: restrict_notification_updates_to_read_flag
-- Historical archive only. Do not apply blindly; reconcile dependencies and migration history first.

-- Allow signed-in users to mark only their own notifications as read.
-- The existing notifications_update_own RLS policy restricts rows by recipient_id.
-- Column-level privilege prevents clients from editing notification content or ownership.
REVOKE UPDATE ON TABLE public.notifications FROM authenticated;
GRANT UPDATE (is_read) ON TABLE public.notifications TO authenticated;

