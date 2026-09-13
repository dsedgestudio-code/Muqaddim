-- 195 — THE FAST IS A SIXTH TICK, AND IT IS NEVER RANKED.
--
-- ── ⚠️ THE RULE THIS PATCH IS BOUND BY ────────────────────────────────────
--
-- CLAUDE.md: **Prayer is never ranked or put on a leaderboard.** Fasting is the
-- same question, and the owner was asked it directly rather than having the
-- same answer assumed for him. His decision: a sixth PRIVATE tick, beside the
-- five prayers, on the same card, with the same privacy — and out of every
-- leaderboard, exactly as prayer is.
--
-- So this table is `prayer_log` in every respect that matters, and the policies
-- below are deliberately copied from it rather than invented. Where they differ
-- from `prayer_log`'s, the difference is a bug.
--
-- ── ⚠️ WHY IT IS NOT A ROW IN `prayer_log` ────────────────────────────────
--
-- It would fit: `prayer_log(user_id, prayed_on, prayer)` with `prayer='fast'`
-- and one more allowed value. It is not, for two reasons.
--
-- `member_scores()` counts rows in `prayer_log`. Adding a sixth kind of row
-- there would put fasting into the leaderboard silently, through a function
-- nobody would think to re-read — which is the exact rule this patch exists to
-- respect. A separate table cannot be counted by accident.
--
-- And `prayer_log.mode` is congregation/individual/qaza, which means nothing
-- for a fast. A column that is meaningless for a sixth of the rows is how a
-- table starts lying about itself.
--
-- ── ⚠️ THE SAME ONE-DAY WINDOW ────────────────────────────────────────────
--
-- `prayer_insert_own` admits only today and yesterday, and the update and
-- delete policies the same. The reason is the one the owner reported himself:
-- "I can lie and mark all the prayers." A backfillable log is a log of what
-- somebody remembered, and a fast is exactly as backfillable as a prayer.
-- Yesterday stays open because somebody who breaks their fast at Maghrib and
-- forgets to tick before sleeping should not lose the day.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TABLE
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS fast_log (
  user_id   UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  fasted_on DATE NOT NULL,
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  -- Every other table in this app carries it, and 183 made it NOT NULL on all
  -- forty-one. `my_halqa_id()` is the same default they use.
  halqa_id  UUID NOT NULL DEFAULT my_halqa_id() REFERENCES halqas(id),
  PRIMARY KEY (user_id, fasted_on)
);

COMMENT ON TABLE fast_log IS
  'One row per person per day fasted. Private, own-rows-only, and deliberately '
  'NOT counted by member_scores() — fasting is never ranked, for the same '
  'reason prayer is not.';

CREATE INDEX IF NOT EXISTS fast_log_user_date ON fast_log (user_id, fasted_on DESC);

ALTER TABLE fast_log ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 POLICIES — copied from `prayer_log`, not invented
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS fast_select_own ON fast_log;
CREATE POLICY fast_select_own ON fast_log
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS fast_insert_own ON fast_log;
CREATE POLICY fast_insert_own ON fast_log
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND fasted_on <= CURRENT_DATE
    AND fasted_on >= CURRENT_DATE - 1
  );

-- No UPDATE policy at all. A fast has nothing to amend — it happened or it did
-- not — so the table is append-and-delete only, which is one fewer way for a
-- row to change under somebody.
DROP POLICY IF EXISTS fast_delete_own ON fast_log;
CREATE POLICY fast_delete_own ON fast_log
  FOR DELETE TO authenticated
  USING (user_id = auth.uid() AND fasted_on >= CURRENT_DATE - 1);

-- ⚠️ THE RESTRICTIVE SEAL, AS ON EVERY OTHER TABLE. Restrictive policies are
-- ANDed with the permissive ones above, so this narrows and never widens. The
-- `user_id = auth.uid()` arm matters for the same reason it does on
-- `prayer_log`: a person whose halqa has changed must still reach their own
-- rows. See `muqaddim-halqa-never-had-two-tenants`.
DROP POLICY IF EXISTS halqa_seal ON fast_log;
CREATE POLICY halqa_seal ON fast_log
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (can_see_halqa(halqa_id) OR user_id = auth.uid());

-- ⚠️ COLUMN-LEVEL, AND THE SET IS CLOSED. `logged_at` and `halqa_id` are not
-- granted: both have defaults that are correct, and a client that could write
-- `halqa_id` could file its rows into another halqa. Patch 184 is the reminder
-- that a column added later is silently absent from a grant like this — if a
-- column is ever added here, this line is the second edit.
GRANT SELECT, DELETE ON fast_log TO authenticated;
GRANT INSERT (user_id, fasted_on) ON fast_log TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 THE MONTH, FOR THE PERSON WHOSE MONTH IT IS
--
-- ⚠️ SECURITY INVOKER. `prayer_month` is DEFINER because an In-Charge and the
-- Nazim are admitted to somebody else's prayer record (patch 165). NOBODY is
-- admitted to somebody else's fasts — the owner chose "private tick" — so this
-- needs no elevation, and giving it any would be handing out an access nobody
-- asked for. Summary RPCs are INVOKER; this is one.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION my_fasts(p_from DATE, p_to DATE)
RETURNS SETOF DATE
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT fasted_on FROM fast_log
   WHERE user_id = auth.uid()
     AND fasted_on BETWEEN p_from AND p_to
   ORDER BY fasted_on;
$$;

REVOKE EXECUTE ON FUNCTION my_fasts(DATE, DATE) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION my_fasts(DATE, DATE) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION — rehearsed as two real members
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  a UUID; b UUID; n BIGINT; v_msg TEXT;
BEGIN
  SELECT id INTO a FROM profiles WHERE is_active ORDER BY created_at LIMIT 1;
  SELECT id INTO b FROM profiles WHERE is_active AND id <> a
    ORDER BY created_at LIMIT 1;

  IF a IS NULL OR b IS NULL THEN
    RAISE NOTICE 'SKIP  need two profiles to rehearse with';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::TEXT, true);
  PERFORM set_config('role', 'authenticated', true);

  INSERT INTO fast_log (user_id, fasted_on) VALUES (a, CURRENT_DATE);
  SELECT count(*) INTO n FROM fast_log WHERE user_id = a;
  RAISE NOTICE '%  a person can tick their own fast: %',
    CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END, n;

  -- Ticking twice is not an error and not two rows.
  BEGIN
    INSERT INTO fast_log (user_id, fasted_on) VALUES (a, CURRENT_DATE);
    RAISE NOTICE 'FAIL  a duplicate tick was accepted';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'OK    one row per person per day';
  END;

  -- ⚠️ BACKFILL IS REFUSED. The whole reason the prayer chips lock.
  BEGIN
    INSERT INTO fast_log (user_id, fasted_on) VALUES (a, CURRENT_DATE - 7);
    RAISE NOTICE 'FAIL  A WEEK OF FASTS COULD BE BACKFILLED';
  EXCEPTION WHEN others THEN
    RAISE NOTICE 'OK    last week cannot be filled in after the fact';
  END;

  -- Yesterday stays open: somebody who slept before ticking keeps the day.
  INSERT INTO fast_log (user_id, fasted_on) VALUES (a, CURRENT_DATE - 1);
  RAISE NOTICE 'OK    yesterday is still tickable';

  -- ⚠️ NOBODY ELSE'S, IN EITHER DIRECTION.
  BEGIN
    INSERT INTO fast_log (user_id, fasted_on) VALUES (b, CURRENT_DATE);
    RAISE NOTICE 'FAIL  A PERSON TICKED SOMEBODY ELSE''S FAST';
  EXCEPTION WHEN others THEN
    RAISE NOTICE 'OK    nobody can tick a fast for another person';
  END;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::TEXT, true);

  SELECT count(*) INTO n FROM fast_log;
  RAISE NOTICE '%  another member sees none of it: % rows',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  SELECT count(*) INTO n FROM my_fasts(CURRENT_DATE - 40, CURRENT_DATE);
  RAISE NOTICE '%  and my_fasts() returns only their own: %',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  PERFORM set_config('role', 'postgres', true);
  PERFORM set_config('request.jwt.claims', NULL, true);

  -- ⚠️ AND THE LEADERBOARD MUST NOT HAVE LEARNED ABOUT IT. The whole rule.
  SELECT count(*) INTO n FROM pg_proc
   WHERE proname IN ('member_scores', 'leaderboard_build_snapshot')
     AND prosrc ILIKE '%fast_log%';
  RAISE NOTICE '%  no scoring function mentions fast_log: %',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  DELETE FROM fast_log;
  RAISE NOTICE 'OK    rehearsal cleaned up';
END
$v$;

COMMIT;
