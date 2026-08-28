-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99z · THE DAILY HABIT
--
-- Everything in this app happens WEEKLY: a programme, a wall post, a monthly
-- Rudad. Prayer happens five times a day. This is the only thing in Muqaddim
-- that gives a member a reason to open it tomorrow, and the reason the member
-- dashboard felt thin — its one progress measure moved once a week.
--
-- The prayer times themselves are already on every screen, computed on-device
-- by `adhan` with no network (rule 14). Only the checkbox was missing.
--
-- ── WHAT IS STORED, AND WHAT DELIBERATELY IS NOT ──────────────────────────
-- A row means "I prayed this". There is NO row meaning "I missed this", and
-- that is a design decision rather than an omission: absence is absence. The
-- database should not hold a record of a person's failures at worship, and
-- nothing here can ever render one.
--
-- ── ⚠️ WHO CAN SEE IT — READ THIS BEFORE CHANGING ANY POLICY ──────────────
-- The owner's decision is that a member's Circle In-Charge can see this, for
-- pastoral follow-up. It is implemented in the narrowest form that delivers
-- that, and the narrowness is the point:
--
--   * `prayer_log` itself is OWN ROWS ONLY. No In-Charge policy, no Nazim
--     policy. Nobody can read another person's prayers row by row.
--   * The In-Charge reaches an AGGREGATE through `circle_prayer_support()` —
--     how many of the last thirty days someone logged, and when they last did.
--     Enough to notice a person who has stopped and call them. Not enough to
--     audit which prayers anyone missed on which day.
--
-- The difference matters. "Has not logged for eleven days" invites a phone
-- call. "Missed Fajr on Tuesday" invites something else, and a member who
-- believes the second is possible will log what looks good rather than what
-- happened — at which point the feature is worse than not having it.
--
-- ⚠️ NEVER PUT THIS ON A LEADERBOARD, in a Rudad, or beside anyone's name.
-- `circle_leaderboard()` is streak-only and must stay that way (rule 21 is the
-- established precedent: Necki points are private even from the person who
-- earned them).
--
-- Run AFTER 99y_peer_visibility.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §6.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. The log ────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS prayer_log (
  user_id    UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  prayed_on  DATE NOT NULL,
  prayer     TEXT NOT NULL
             CHECK (prayer IN ('fajr', 'dhuhr', 'asr', 'maghrib', 'isha')),
  logged_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  -- The natural key IS the fact. Logging the same prayer twice is the same
  -- statement made twice, not two prayers, so the PK makes it idempotent and
  -- an offline replay cannot double-count.
  PRIMARY KEY (user_id, prayed_on, prayer)
);

-- The queries are always "this person, recently" — the PK's leading column
-- covers that, and a second index would earn nothing.

ALTER TABLE prayer_log ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "prayer_select_own" ON prayer_log;
DROP POLICY IF EXISTS "prayer_insert_own" ON prayer_log;
DROP POLICY IF EXISTS "prayer_delete_own" ON prayer_log;

-- ⚠️ OWN ROWS ONLY, AND NO SECOND SELECT POLICY. Not the In-Charge, not the
-- Nazim. If a policy is ever added here, read the header first — the pastoral
-- access is deliberately an aggregate function, not a row grant.
CREATE POLICY "prayer_select_own" ON prayer_log FOR SELECT
  USING (user_id = auth.uid());

-- Not in the future. Logging Isha at noon tomorrow is either a mistake or a
-- game being played with the streak, and neither should be storable.
CREATE POLICY "prayer_insert_own" ON prayer_log FOR INSERT
  WITH CHECK (user_id = auth.uid() AND prayed_on <= CURRENT_DATE);

-- Unticking is allowed. A checkbox you cannot uncheck is a trap, and an honest
-- correction has to be possible or the whole record stops being honest.
CREATE POLICY "prayer_delete_own" ON prayer_log FOR DELETE
  USING (user_id = auth.uid());

GRANT SELECT, INSERT, DELETE ON prayer_log TO authenticated;

-- ⚠️ NO UPDATE, AND DO NOT GRANT IT LATER. There is nothing to change about a
-- row whose entire content IS its primary key — the only honest operations are
-- "insert it" and "delete it".
--
-- The client WILL provoke a 42501 here if it ever calls a plain upsert, because
-- PostgREST compiles that to `INSERT ... ON CONFLICT DO UPDATE`. Postgres then
-- helpfully suggests:
--
--     GRANT UPDATE ON public.prayer_log TO authenticated;
--
-- That hint is wrong for this table. The fix is on the client: the Dart calls
-- `upsert(..., ignoreDuplicates: true)`, which is `ON CONFLICT DO NOTHING` and
-- needs INSERT alone. See `PrayerActions.setPrayer`.
REVOKE UPDATE ON prayer_log FROM anon, authenticated;


-- ── §2. Your own streak ────────────────────────────────────────────────────
--
-- A DAY counts when all five are logged. Partial days do not extend a streak
-- and do not break one — they simply are not counted, because a person who
-- prayed four is not a person who failed.
--
-- ⚠️ TODAY NEVER BREAKS A STREAK. The window starts at yesterday unless today
-- is already complete: at 9am nobody has prayed Isha, and a streak that reads
-- zero every morning would be telling the truth in the least useful possible
-- way. This is the single most important line in the file for whether the
-- feature feels encouraging or punishing.
CREATE OR REPLACE FUNCTION my_prayer_streak()
RETURNS INT AS $$
DECLARE
  v_day    DATE := CURRENT_DATE;
  v_streak INT  := 0;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM prayer_log
                  WHERE user_id = auth.uid() AND prayed_on = v_day
                  GROUP BY prayed_on HAVING COUNT(*) = 5) THEN
    v_day := v_day - 1;
  END IF;

  LOOP
    EXIT WHEN NOT EXISTS (
      SELECT 1 FROM prayer_log
       WHERE user_id = auth.uid() AND prayed_on = v_day
       GROUP BY prayed_on HAVING COUNT(*) = 5);
    v_streak := v_streak + 1;
    v_day := v_day - 1;
  END LOOP;

  RETURN v_streak;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION my_prayer_streak() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION my_prayer_streak() TO authenticated;


-- ── §3. What the In-Charge sees ────────────────────────────────────────────
--
-- The owner's pastoral access, in its narrowest useful form. Counts and a last
-- date — never which prayer, never which day.
--
-- SECURITY DEFINER because `prayer_log` is own-rows-only and must stay that
-- way; this function is the sanctioned exception and the authorisation check
-- inside it is therefore the only gate.
--
-- Members with NOTHING logged are included, with zero. They are the ones the
-- In-Charge most needs to see, and a query that only returned people who had
-- logged would hide exactly the person worth calling.
CREATE OR REPLACE FUNCTION circle_prayer_support()
RETURNS TABLE (
  member_id     UUID,
  full_name     TEXT,
  phone         TEXT,
  days_logged   INT,
  last_logged   DATE
) AS $$
BEGIN
  IF NOT (is_circle_incharge() OR is_nazim()) THEN
    RAISE EXCEPTION 'Only a Circle In-Charge can see this';
  END IF;

  RETURN QUERY
  SELECT p.id,
         p.full_name,
         p.phone,
         COALESCE(s.days, 0)::INT,
         s.last_day
  FROM profiles p
  LEFT JOIN LATERAL (
    SELECT COUNT(DISTINCT l.prayed_on)::INT AS days,
           MAX(l.prayed_on)                 AS last_day
    FROM prayer_log l
    WHERE l.user_id = p.id
      AND l.prayed_on > CURRENT_DATE - 30
  ) s ON TRUE
  WHERE p.is_active
    AND p.circle_id IS NOT NULL
    -- The Nazim sees every circle; an In-Charge sees only their own.
    AND (is_nazim() OR p.circle_id = my_circle_id())
  ORDER BY COALESCE(s.days, 0), p.full_name;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION circle_prayer_support() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION circle_prayer_support() TO authenticated;


-- ── §4. Badges beyond the programme ────────────────────────────────────────
--
-- The catalogue measured ONE axis — consecutive programmes — which is why a
-- member's honours felt thin: attending is a weekly act, so the whole shelf
-- moved once a week and only for people who could attend.
--
-- `category` groups a badge by where it came from; `is_secret` hides it until
-- it is earned. Both default to the existing behaviour, so every badge already
-- awarded keeps its meaning.
ALTER TABLE achievements
  ADD COLUMN IF NOT EXISTS category TEXT NOT NULL DEFAULT 'programme'
    CHECK (category IN ('belonging', 'programme', 'prayer', 'library',
                        'aanat', 'standing'));

-- ⚠️ SHOW THE NEXT RUNG, HIDE THE REST — not "hide everything".
-- A hidden ladder is a ladder nobody climbs: "3 more to Ten Strong" is the
-- entire engine of an earned badge. Secrets are for delight, so only the ones
-- that are genuinely a surprise carry this flag, and the screen shows the next
-- unearned tier of each track regardless.
ALTER TABLE achievements
  ADD COLUMN IF NOT EXISTS is_secret BOOLEAN NOT NULL DEFAULT FALSE;

-- The descriptions do a job. "Attended ten programmes in a row" states a rule;
-- a badge should tell you what you did in a way you would repeat to somebody.
INSERT INTO achievements (code, name, description, icon, points, is_major,
                          category, is_secret) VALUES
  -- ── Prayer ───────────────────────────────────────────────────────────────
  ('prayer_first', 'The First Rak''ah',
   'Logged your first prayer. Everything starts somewhere.',
   'self_improvement', 5, FALSE, 'prayer', FALSE),
  ('prayer_7', 'Seven Days Whole',
   'A full week with all five prayers logged every single day.',
   'brightness_low', 40, FALSE, 'prayer', FALSE),
  ('prayer_30', 'A Month of Mornings',
   'Thirty days, five prayers a day, without a gap.',
   'brightness_high', 150, TRUE, 'prayer', FALSE),
  ('prayer_100', 'Hundred Days',
   'One hundred consecutive days complete. This is a discipline now.',
   'auto_awesome', 400, TRUE, 'prayer', FALSE),
  -- The hard one, and a quiet one. Fajr is the prayer people miss.
  ('prayer_fajr_14', 'Before the Sun',
   'Fourteen days running, Fajr logged every one of them.',
   'wb_twilight', 120, FALSE, 'prayer', TRUE),

  -- ── Library ──────────────────────────────────────────────────────────────
  ('books_1', 'First Borrowing',
   'Took a book from the library and brought it back.',
   'menu_book', 10, FALSE, 'library', FALSE),
  ('books_10', 'Bookworm',
   'Ten books returned — every one of them on time.',
   'auto_stories', 80, FALSE, 'library', FALSE),
  ('books_25', 'The Reading Habit',
   'Twenty-five books. The librarian knows your name.',
   'local_library', 200, TRUE, 'library', FALSE),

  -- ── Aanat ────────────────────────────────────────────────────────────────
  -- ⚠️ CONSISTENCY, NEVER AMOUNT. A badge for how much someone gave makes what
  -- they can afford into a public fact, and the people who would notice are
  -- the ones who can least afford it. Every badge here is equally reachable on
  -- any income.
  ('aanat_3', 'Three Months Steady',
   'Contributed three months running, whatever the amount.',
   'volunteer_activism', 30, FALSE, 'aanat', FALSE),
  ('aanat_12', 'A Full Year',
   'Twelve consecutive months. Not one missed.',
   'workspace_premium', 250, TRUE, 'aanat', FALSE),

  -- ── Belonging ────────────────────────────────────────────────────────────
  -- Given for arriving, not achieving. Hidden until earned because there is
  -- nothing to aim at — you cannot work towards being welcomed.
  ('joined_circle', 'One of Us',
   'Your circle approved you. Welcome.',
   'groups', 0, FALSE, 'belonging', TRUE)
ON CONFLICT (code) DO UPDATE
  SET name        = EXCLUDED.name,
      description = EXCLUDED.description,
      icon        = EXCLUDED.icon,
      category    = EXCLUDED.category,
      is_secret   = EXCLUDED.is_secret;

-- The six original badges predate `category` and take its default of
-- 'programme', which is what they are. Named explicitly so a future reader is
-- not left wondering whether the default was intended.
UPDATE achievements SET category = 'programme'
 WHERE code IN ('first_program', 'streak_3', 'streak_10',
                'streak_25', 'streak_50', 'perfect_month');


-- ── §5. Awarding them ──────────────────────────────────────────────────────
--
-- Server-side only, like every other award: `member_achievements` has no
-- client INSERT policy (99d §2), so a member cannot grant themselves anything.
--
-- Runs on the caller's own data via auth.uid(). Cheap enough to call after a
-- prayer is logged, and idempotent — the UNIQUE on
-- (entity_type, entity_id, achievement_id) makes a re-award a no-op.
CREATE OR REPLACE FUNCTION award_prayer_achievements()
RETURNS VOID AS $$
DECLARE
  v_me     UUID := auth.uid();
  v_streak INT;
  v_any    BOOLEAN;
  v_fajr   INT;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT EXISTS (SELECT 1 FROM prayer_log WHERE user_id = v_me) INTO v_any;
  v_streak := my_prayer_streak();

  -- Consecutive days ending yesterday-or-today with Fajr logged.
  SELECT COUNT(*) INTO v_fajr
  FROM generate_series(0, 13) AS g(n)
  WHERE EXISTS (SELECT 1 FROM prayer_log
                 WHERE user_id = v_me AND prayer = 'fajr'
                   AND prayed_on = CURRENT_DATE - g.n);

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', v_me, a.id
  FROM achievements a
  WHERE (a.code = 'prayer_first'   AND v_any)
     OR (a.code = 'prayer_7'       AND v_streak >= 7)
     OR (a.code = 'prayer_30'      AND v_streak >= 30)
     OR (a.code = 'prayer_100'     AND v_streak >= 100)
     OR (a.code = 'prayer_fajr_14' AND v_fajr   >= 14)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_prayer_achievements() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION award_prayer_achievements() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'prayer_log exists' AS check, COUNT(*) AS columns,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'prayer_log';

SELECT 'prayer_log RLS enabled' AS check,
       CASE WHEN relrowsecurity THEN 'OK'
            ELSE 'FAIL — everyone can read everyone''s prayers' END AS status
FROM pg_class WHERE oid = 'prayer_log'::regclass;

-- ⚠️ THE ONE THAT MATTERS MOST. Exactly one SELECT policy, and it must be the
-- own-rows one. A second SELECT policy here — however well meant — turns a
-- private record into a supervised one, which is the failure this design is
-- built to prevent. Read the header before "fixing" this.
SELECT 'exactly one SELECT policy, own rows' AS check,
       COUNT(*) AS select_policies,
       CASE WHEN COUNT(*) = 1
             AND MIN(pg_get_expr(polqual, polrelid)) LIKE '%auth.uid()%'
            THEN 'OK'
            ELSE 'FAIL — prayers are readable by someone else' END AS status
FROM pg_policy
WHERE polrelid = 'prayer_log'::regclass AND polcmd = 'r';

SELECT 'no client UPDATE on prayer_log' AS check,
       COUNT(*) AS grants,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public' AND table_name = 'prayer_log'
  AND grantee IN ('anon', 'authenticated') AND privilege_type = 'UPDATE';

-- The pastoral function must check who is asking. It is SECURITY DEFINER over
-- a table nobody else may read, so its own gate is the only one.
SELECT 'support function checks the caller' AS check,
       CASE WHEN prosrc LIKE '%is_circle_incharge%'
            THEN 'OK'
            ELSE 'FAIL — anyone could read the whole circle' END AS status
FROM pg_proc WHERE proname = 'circle_prayer_support';

-- ...and it must return only aggregates. A `prayer` or `prayed_on` column in
-- its signature would make it a line-by-line audit of somebody's worship.
SELECT 'support function is aggregate only' AS check,
       pg_get_function_result(oid) AS returns,
       CASE WHEN pg_get_function_result(oid) NOT LIKE '%prayer %'
             AND pg_get_function_result(oid) NOT LIKE '%prayed_on%'
            THEN 'OK'
            ELSE 'FAIL — this exposes individual prayers' END AS status
FROM pg_proc WHERE proname = 'circle_prayer_support';

SELECT 'new badge columns' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'achievements'
  AND column_name IN ('category', 'is_secret');

SELECT 'catalogue by category' AS check,
       category,
       COUNT(*) AS badges,
       COUNT(*) FILTER (WHERE is_secret) AS secret,
       'INFO' AS status
FROM achievements GROUP BY category ORDER BY 3 DESC;

-- Awards are still server-side only. If a write policy ever appears here, a
-- member can grant themselves every badge in the catalogue.
SELECT 'member_achievements still has no write policy' AS check,
       COUNT(*) AS write_policies,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'member_achievements'::regclass AND polcmd <> 'r';
