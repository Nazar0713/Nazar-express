-- Allow signed-in users to mark only their own notifications as read.
-- The existing notifications_update_own RLS policy restricts rows by recipient_id.
-- Column-level privilege prevents clients from editing notification content or ownership.
REVOKE UPDATE ON TABLE public.notifications FROM authenticated;
GRANT UPDATE (is_read) ON TABLE public.notifications TO authenticated;
