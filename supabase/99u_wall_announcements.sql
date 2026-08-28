-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99u · WALLS ARE THE IN-CHARGE'S, RESPONSES ARE EVERYONE'S
--
-- The owner's rule: a wall is a NOTICEBOARD, not a conversation. The In-Charge
-- writes; everyone else receives an announcement and answers it.
--
-- What contradicted that before this file:
--
--   1. `wall_insert` (99d §5) already restricted a CIRCLE wall to the Circle
--      In-Charge and the Nazim — but a POCKET wall let `pocket_id =
--      my_pocket_id()` and any row in `org_members` post. So the rule held on
--      one wall and not the other, for no reason anybody wrote down.
--
--   2. There was no way to ANSWER a post. `in_app_notifications` carries a
--      `type` and a `data` JSONB, but clients are granted UPDATE on `is_read`
--      and nothing else (99g) — deliberately, because a client that can write
--      that table can forge a message from the Nazim. So a response could not
--      live on the notification, and had nowhere else to go.
--
-- ── WHY A FLAG AND NOT EVERY POST ─────────────────────────────────────────
-- `asks_rsvp` defaults FALSE. "Aanat is due on the 5th" with an *I'll attend*
-- button under it is worse than no button: it trains people that the control
-- is decoration. The In-Charge ticks the box when the post is an invitation.
--
-- ── WHY A TABLE AND NOT A COUNTER ─────────────────────────────────────────
-- One row per person per post, so a member can CHANGE their answer, and so the
-- In-Charge can see WHO is coming rather than only how many. Attendance is the
-- thing this organisation runs on; a bare count would have to be rebuilt into
-- this within a month.
--
-- Run AFTER 99t_wall.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §6.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Does this post ask for an answer? ──────────────────────────────────

ALTER TABLE wall_posts
  ADD COLUMN IF NOT EXISTS asks_rsvp BOOLEAN NOT NULL DEFAULT FALSE;


-- ── §2. The answers ────────────────────────────────────────────────────────
--
-- `response` is TEXT with a CHECK rather than an enum: adding a fourth answer
-- later is an ALTER of the constraint, where an enum would need a type
-- migration and a rewrite of every dependent view.
--
-- ⚠️ `check` is a RESERVED WORD — legal as an AS alias in §6, illegal as a
-- column name here. The column is `response`.

CREATE TABLE IF NOT EXISTS wall_post_responses (
  post_id     UUID NOT NULL REFERENCES wall_posts(id) ON DELETE CASCADE,
  user_id     UUID NOT NULL REFERENCES profiles(id)   ON DELETE CASCADE,
  response    TEXT NOT NULL CHECK (response IN ('yes', 'no', 'maybe')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ,
  PRIMARY KEY (post_id, user_id)
);

-- The In-Charge's question is "who has answered this post", never "what has
-- this person answered everywhere" — so the PK's leading column is the one
-- that gets scanned and no second index is needed.

DROP TRIGGER IF EXISTS wall_post_responses_updated_at ON wall_post_responses;
CREATE TRIGGER wall_post_responses_updated_at
  BEFORE UPDATE ON wall_post_responses
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

ALTER TABLE wall_post_responses ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "wall_rsvp_select" ON wall_post_responses;
DROP POLICY IF EXISTS "wall_rsvp_insert" ON wall_post_responses;
DROP POLICY IF EXISTS "wall_rsvp_update" ON wall_post_responses;
DROP POLICY IF EXISTS "wall_rsvp_delete" ON wall_post_responses;

-- ── Who may READ an answer ────────────────────────────────────────────────
-- Anyone who can see the POST. The EXISTS subquery is itself subject to
-- `wall_posts`'s own RLS for the calling user, so this inherits
-- `wall_select_circle` / `wall_select_pocket` exactly rather than restating
-- them — two copies of a visibility rule is two chances to drift apart.
--
-- This is deliberately not private. An RSVP is a public commitment to the
-- people you are meeting; seeing who else is coming is most of the point.
CREATE POLICY "wall_rsvp_select" ON wall_post_responses FOR SELECT
  USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id));

-- ── Who may WRITE one ─────────────────────────────────────────────────────
-- Yourself, on a post you can see, that actually asked. The `asks_rsvp` test
-- is here and not only in the UI: without it, a crafted request could attach
-- answers to a plain announcement and the In-Charge's screen would start
-- reporting attendance for a post that never invited anyone.
CREATE POLICY "wall_rsvp_insert" ON wall_post_responses FOR INSERT
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (SELECT 1 FROM wall_posts w
                 WHERE w.id = post_id AND w.asks_rsvp)
  );

-- Changing your mind is the normal case, not an edge case.
CREATE POLICY "wall_rsvp_update" ON wall_post_responses FOR UPDATE
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Withdrawing entirely — different from answering "no", which is information
-- the In-Charge can plan around.
CREATE POLICY "wall_rsvp_delete" ON wall_post_responses FOR DELETE
  USING (user_id = auth.uid());

GRANT SELECT, INSERT, UPDATE, DELETE ON wall_post_responses TO authenticated;

-- ⚠️ COLUMN-LIST GRANT, same hazard class as `profiles` (see 99s §3a). Only
-- `response` may be rewritten: without this an author could UPDATE `post_id`
-- and move their answer onto a different post.
REVOKE UPDATE ON wall_post_responses FROM authenticated;
GRANT UPDATE (response) ON wall_post_responses TO authenticated;


-- ── §3. Narrowing the pocket wall ──────────────────────────────────────────
--
-- The circle branch is unchanged from 99d §5 and is repeated in full because a
-- policy cannot be edited in place — DROP and CREATE replaces the whole
-- expression, so anything omitted here is REVOKED, not inherited.
--
-- Gone from the pocket branch:
--     OR pocket_id = my_pocket_id()
--     OR pocket_id IN (SELECT pocket_id FROM org_members WHERE profile_id = auth.uid())
-- Both of those are "any member of this pocket", which is exactly the rule
-- being removed.
--
-- `is_pocket_incharge()` is a GLOBAL flag on the profile, not a per-pocket
-- one — so it must be paired with `pocket_id = my_pocket_id()` or a Pocket
-- In-Charge could post to somebody else's pocket. `wall_delete_scoped` (99
-- §6.7) already pairs them; this now matches.

DROP POLICY IF EXISTS "wall_insert" ON wall_posts;
CREATE POLICY "wall_insert" ON wall_posts FOR INSERT WITH CHECK (
  posted_by = auth.uid() AND (
    is_nazim()
    OR (wall_type = 'circle'
        AND is_circle_incharge() AND circle_id = my_circle_id())
    OR (wall_type = 'pocket' AND (
          is_bazm_incharge()
       OR (is_pocket_incharge() AND pocket_id = my_pocket_id())))
  )
);


-- ── §4. What the In-Charge reads ───────────────────────────────────────────
--
-- Counts, not rows. A 200-member circle answering 20 posts is 4000 rows, and
-- PostgREST truncates a request at 1000 without saying so — a feed that loaded
-- the raw answers would silently under-report attendance on the busiest walls,
-- which is the one case where it matters.
--
-- security_invoker = true, so the caller's RLS narrows it. Without that this
-- view would report answer counts for every wall in the organisation to
-- anybody who selected from it.
DROP VIEW IF EXISTS wall_rsvp_counts;
CREATE VIEW wall_rsvp_counts WITH (security_invoker = true) AS
SELECT r.post_id,
       COUNT(*) FILTER (WHERE r.response = 'yes')   AS yes_count,
       COUNT(*) FILTER (WHERE r.response = 'no')    AS no_count,
       COUNT(*) FILTER (WHERE r.response = 'maybe') AS maybe_count,
       COUNT(*)                                     AS total_count
FROM wall_post_responses r
GROUP BY r.post_id;

GRANT SELECT ON wall_rsvp_counts TO authenticated;


-- ── §5. The notification says what kind of post it is ──────────────────────
--
-- Replaces 99t §4. Two changes, both so the notification can be ACTED ON
-- rather than only read:
--
--   * `data` carries `asks_rsvp`, so the client can render the answer buttons
--     from the notification row alone without fetching the post first.
--   * the type splits: `wall_post` for a plain announcement, `wall_rsvp` for
--     one that wants an answer. A prefix is what every other badge in this app
--     keys on (see `markTypeRead`), and an invitation the member has not
--     answered should not be cleared by the same sweep that clears news.
--
-- Everything else is carried over verbatim from 99t and its reasoning still
-- holds: SECURITY DEFINER because `notify_user` is revoked from
-- `authenticated`; set-based INSERT rather than a loop; `profiles` only, so
-- dormant `org_members` with no login are excluded by construction; and never
-- the author, because being told about your own post makes the badge lie.
CREATE OR REPLACE FUNCTION trigger_wall_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who   TEXT;
  v_where TEXT;
BEGIN
  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.posted_by;

  IF NEW.wall_type = 'circle' THEN
    SELECT name INTO v_where FROM circles WHERE id = NEW.circle_id;
  ELSE
    SELECT name INTO v_where FROM pockets WHERE id = NEW.pocket_id;
  END IF;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         COALESCE(v_where, 'Your wall'),
         COALESCE(v_who, 'Your In-Charge') ||
           CASE WHEN NEW.asks_rsvp THEN ' is asking: ' ELSE ' posted: ' END ||
           CASE WHEN length(NEW.content) > 90
                THEN left(NEW.content, 90) || '…'
                ELSE NEW.content END,
         CASE WHEN NEW.asks_rsvp THEN 'wall_rsvp' ELSE 'wall_post' END,
         jsonb_build_object('post_id',   NEW.id,
                            'wall_type', NEW.wall_type,
                            'asks_rsvp', NEW.asks_rsvp)
    FROM profiles p
   WHERE p.is_active
     AND p.id <> NEW.posted_by
     AND ((NEW.wall_type = 'circle' AND p.circle_id = NEW.circle_id)
       OR (NEW.wall_type = 'pocket' AND p.pocket_id = NEW.pocket_id));

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Realtime, so an In-Charge watching a gathering fill up sees it fill up.
DO $pub$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE wall_post_responses;
EXCEPTION WHEN duplicate_object THEN
  NULL;
END
$pub$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6. VERIFICATION — every `status` column must read OK
--
-- Catalog queries only. Nothing here selects FROM a table this file creates:
-- relation names are resolved during parse analysis, so a CASE guard cannot
-- protect a statement that names a missing relation — it aborts the whole
-- script and the Supabase editor's transaction rolls back the DDL that was
-- fine. That is what happened to 99r.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'asks_rsvp column' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'wall_posts'
  AND column_name = 'asks_rsvp';

SELECT 'responses table' AS check, COUNT(*) AS columns,
       CASE WHEN COUNT(*) = 5 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'wall_post_responses';

SELECT 'responses RLS enabled' AS check,
       CASE WHEN relrowsecurity THEN 'OK'
            ELSE 'FAIL — every answer is world-readable' END AS status
FROM pg_class WHERE oid = 'wall_post_responses'::regclass;

SELECT 'four response policies' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy WHERE polrelid = 'wall_post_responses'::regclass;

-- THE ONE THIS FILE EXISTS FOR. A pocket wall must no longer accept a post
-- from an ordinary pocket member, so neither of the two removed clauses may
-- survive anywhere in the expression.
SELECT 'pocket wall is In-Charge only' AS check,
       CASE WHEN pg_get_expr(polwithcheck, polrelid) NOT LIKE '%org_members%'
             AND pg_get_expr(polwithcheck, polrelid)
                 NOT LIKE '%pocket_id = my_pocket_id() OR%'
            THEN 'OK'
            ELSE 'FAIL — any pocket member can still post' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_insert';

-- The circle branch must NOT have been lost while rewriting the pocket one.
-- DROP + CREATE replaces the whole expression, so an omission here is a
-- silent revocation, not an inheritance.
SELECT 'circle branch still intact' AS check,
       CASE WHEN pg_get_expr(polwithcheck, polrelid) LIKE '%is_circle_incharge%'
            THEN 'OK'
            ELSE 'FAIL — the Circle In-Charge can no longer post' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_insert';

-- A Pocket In-Charge must be pinned to their OWN pocket. `is_pocket_incharge()`
-- is a global profile flag; unpaired, it lets them post to any pocket's wall.
SELECT 'pocket IC is pinned to own pocket' AS check,
       CASE WHEN pg_get_expr(polwithcheck, polrelid)
                 LIKE '%is_pocket_incharge() AND pocket_id = my_pocket_id()%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_insert';

-- Only `response` may be rewritten. A table-wide UPDATE grant would let an
-- answer be moved onto another post by updating post_id.
SELECT 'update grant is response-only' AS check,
       COALESCE(string_agg(column_name, ', ' ORDER BY column_name),
                '(none)') AS columns,
       CASE WHEN COUNT(*) = 1 AND MIN(column_name) = 'response'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public' AND table_name = 'wall_post_responses'
  AND grantee = 'authenticated' AND privilege_type = 'UPDATE';

SELECT 'counts view is security_invoker' AS check,
       CASE WHEN 'security_invoker=true' = ANY(c.reloptions)
            THEN 'OK'
            ELSE 'FAIL — leaks every wall''s answers to everyone' END AS status
FROM pg_class c WHERE c.oid = 'wall_rsvp_counts'::regclass;

-- Still INSERT-only. If this ever fires on UPDATE, ticking the RSVP box on an
-- existing post re-notifies the whole circle.
SELECT 'notify fires on INSERT only' AS check,
       CASE WHEN (tgtype & 4) > 0 AND (tgtype & 16) = 0
            THEN 'OK' ELSE 'FAIL — an edit would re-notify everyone' END
         AS status
FROM pg_trigger
WHERE tgrelid = 'wall_posts'::regclass AND tgname = 'wall_posts_notify';

SELECT 'notify emits the wall_rsvp type' AS check,
       CASE WHEN prosrc LIKE '%wall_rsvp%' AND prosrc LIKE '%asks_rsvp%'
            THEN 'OK'
            ELSE 'FAIL — 99t''s version is still installed' END AS status
FROM pg_proc WHERE proname = 'trigger_wall_notify';

-- Informational: posts that ask for an answer, and how many have come back.
SELECT 'open invitations' AS check,
       COUNT(*) AS posts_asking,
       'INFO' AS status
FROM wall_posts WHERE asks_rsvp;
