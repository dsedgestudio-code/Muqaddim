-- ---------------------------------------------------------------------------
-- MUQADDIM — 212 · WALL POWERHOUSE: READ LEDGER, LOCKED POLLS, EVENTS & NUDGES
-- ---------------------------------------------------------------------------

-- §1. Wall post metadata
ALTER TABLE public.wall_posts
  ADD COLUMN IF NOT EXISTS is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS event_date TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS event_location TEXT;

-- §2. Seen-by read ledger
CREATE TABLE IF NOT EXISTS public.wall_post_reads (
  post_id     UUID NOT NULL REFERENCES public.wall_posts(id) ON DELETE CASCADE,
  user_id     UUID NOT NULL REFERENCES public.profiles(id)   ON DELETE CASCADE,
  read_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (post_id, user_id)
);

ALTER TABLE public.wall_post_reads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "wall_post_reads_select" ON public.wall_post_reads;
CREATE POLICY "wall_post_reads_select" ON public.wall_post_reads FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.wall_posts w WHERE w.id = post_id));

DROP POLICY IF EXISTS "wall_post_reads_insert" ON public.wall_post_reads;
CREATE POLICY "wall_post_reads_insert" ON public.wall_post_reads FOR INSERT
  WITH CHECK (user_id = auth.uid());

GRANT SELECT, INSERT ON public.wall_post_reads TO authenticated;

-- §3. Micro-polls
CREATE TABLE IF NOT EXISTS public.wall_polls (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id     UUID NOT NULL UNIQUE REFERENCES public.wall_posts(id) ON DELETE CASCADE,
  question    TEXT NOT NULL,
  options     JSONB NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.wall_polls ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "wall_polls_select" ON public.wall_polls;
CREATE POLICY "wall_polls_select" ON public.wall_polls FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.wall_posts w WHERE w.id = post_id));

DROP POLICY IF EXISTS "wall_polls_insert" ON public.wall_polls;
CREATE POLICY "wall_polls_insert" ON public.wall_polls FOR INSERT
  WITH CHECK (
    EXISTS (SELECT 1 FROM public.wall_posts w WHERE w.id = post_id AND (w.posted_by = auth.uid() OR is_nazim()))
  );

GRANT SELECT, INSERT, DELETE ON public.wall_polls TO authenticated;

CREATE TABLE IF NOT EXISTS public.wall_poll_votes (
  poll_id     UUID NOT NULL REFERENCES public.wall_polls(id) ON DELETE CASCADE,
  user_id     UUID NOT NULL REFERENCES public.profiles(id)   ON DELETE CASCADE,
  option_id   TEXT NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (poll_id, user_id)
);

ALTER TABLE public.wall_poll_votes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "wall_poll_votes_select" ON public.wall_poll_votes;
CREATE POLICY "wall_poll_votes_select" ON public.wall_poll_votes FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.wall_polls p WHERE p.id = poll_id));

DROP POLICY IF EXISTS "wall_poll_votes_insert" ON public.wall_poll_votes;
CREATE POLICY "wall_poll_votes_insert" ON public.wall_poll_votes FOR INSERT
  WITH CHECK (user_id = auth.uid());

-- Locked voting: NO UPDATE allowed!
REVOKE UPDATE ON public.wall_poll_votes FROM authenticated, anon;
GRANT SELECT, INSERT ON public.wall_poll_votes TO authenticated;

-- Realtime publication for live voting updates
DO $pub$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.wall_poll_votes;
EXCEPTION WHEN duplicate_object THEN
  NULL;
END
$pub$;

-- §4. Automatic in-app nudge (Nazim & In-Charges only)
CREATE OR REPLACE FUNCTION public.send_wall_nudge(
  p_post_id UUID,
  p_target_user_id UUID
) RETURNS VOID AS $fn$
DECLARE
  v_caller UUID := auth.uid();
  v_post RECORD;
  v_caller_profile RECORD;
BEGIN
  IF v_caller IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT role, is_circle_incharge, is_pocket_incharge, is_bazm_incharge, circle_id, pocket_id
    INTO v_caller_profile
    FROM public.profiles WHERE id = v_caller;

  SELECT * INTO v_post FROM public.wall_posts WHERE id = p_post_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Post not found';
  END IF;

  IF NOT (
    v_caller_profile.role = 'nazim'
    OR (v_post.wall_type = 'circle' AND v_caller_profile.is_circle_incharge AND v_caller_profile.circle_id = v_post.circle_id)
    OR (v_post.wall_type = 'pocket' AND (v_caller_profile.is_pocket_incharge OR v_caller_profile.is_bazm_incharge) AND v_caller_profile.pocket_id = v_post.pocket_id)
  ) THEN
    RAISE EXCEPTION 'Only the Nazim or In-Charge may send a notice reminder';
  END IF;

  INSERT INTO public.in_app_notifications (user_id, title, body, type, data)
  VALUES (
    p_target_user_id,
    'Notice Reminder',
    'Please review the announcement on your ' ||
      CASE WHEN v_post.wall_type = 'circle' THEN 'Circle'
           WHEN v_post.wall_type = 'pocket' THEN 'Pocket'
           ELSE 'Jamiyat' END || ' Wall.',
    'nudge',
    jsonb_build_object(
      'post_id', p_post_id,
      'wall_type', v_post.wall_type,
      'nudge_id', gen_random_uuid()
    )
  );
END;
$fn$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE ALL ON FUNCTION public.send_wall_nudge(UUID, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.send_wall_nudge(UUID, UUID) TO authenticated;
