-- ---------------------------------------------------------------------------
-- MUQADDIM — 211 · CLEAR AND DISMISS NOTIFICATIONS
--
-- 99g revoked DELETE on in_app_notifications so clients could not purge rows
-- unmanaged. Users now need the ability to dismiss individual notifications
-- and clear their read history.
--
-- Policy is strictly scoped to user_id = auth.uid() so nobody can delete
-- another member's notifications.
-- ---------------------------------------------------------------------------

GRANT DELETE ON public.in_app_notifications TO authenticated;

DROP POLICY IF EXISTS "notif_delete_own" ON public.in_app_notifications;
CREATE POLICY "notif_delete_own" ON public.in_app_notifications FOR DELETE
  USING (user_id = auth.uid());
