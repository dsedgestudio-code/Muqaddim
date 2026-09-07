-- 165 — prayers gain a mode, a halqa, a logging window, and a reader.
--
-- Run AFTER 164. IDEMPOTENT. See LEADERBOARD.md.
--
-- ── ⚠️ THIS REVERSES A DELIBERATE DESIGN, ON THE OWNER'S INSTRUCTION ────────
--
-- `99z_prayer_log.sql` argues at length that an In-Charge should see only an
-- AGGREGATE — days logged in the last thirty, and when somebody last logged —
-- and never which prayer was missed on which day:
--
--   "'Has not logged for eleven days' invites a phone call. 'Missed Fajr on
--    Tuesday' invites something else, and a member who believes the second is
--    possible will log what looks good rather than what happened — at which
--    point the feature is worse than not having it."
--
-- That reasoning still stands on its own terms. The owner has ruled that the
-- structural need outweighs it: prayers now carry ranking, and a figure that
-- decides a leaderboard cannot be one nobody may inspect. Its header says
-- "READ THIS BEFORE CHANGING ANY POLICY", so this is written down as a
-- DECISION and not left to look like a policy somebody forgot.
--
-- ── ⚠️ AND THE HOLE THAT OPENS THE MOMENT IT DOES ───────────────────────────
--
-- `prayer_log` has NO `halqa_id` and NO seal. It was safe for exactly one
-- reason: `user_id = auth.uid()` means you can read one person's rows and that
-- person is you — inherently tenant-proof, whatever the tenancy model. A
-- cross-member read destroys that property, and it becomes the same class of
-- hole patch 161 spent a whole patch closing. The column and the seal land in
-- THIS patch, before the reader, not after it.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · How it was prayed
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ 'individual' AND 'congregation' SCORE THE SAME. The owner's decision: the
-- colour tells the In-Charge the story, it does not move the ranking. 'qaza'
-- scores NOTHING — it is a record of a prayer made up late, not a credit.
ALTER TABLE prayer_log ADD COLUMN IF NOT EXISTS mode TEXT NOT NULL
  DEFAULT 'individual';

ALTER TABLE prayer_log DROP CONSTRAINT IF EXISTS prayer_log_mode_check;
ALTER TABLE prayer_log ADD CONSTRAINT prayer_log_mode_check
  CHECK (mode IN ('individual', 'congregation', 'qaza'));

COMMENT ON COLUMN prayer_log.mode IS
  'individual (yellow) | congregation (blue) | qaza (red). The first two '
  'score identically; qaza scores nothing. Absence of a row is grey.';

-- Existing rows predate the distinction and become 'individual' by the column
-- default — the neutral case, and it preserves their scoring value exactly,
-- since congregation is worth the same.

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · Tenancy, BEFORE anybody else can read it
-- ═══════════════════════════════════════════════════════════════════════════
ALTER TABLE prayer_log ADD COLUMN IF NOT EXISTS halqa_id UUID
  REFERENCES halqas(id);

UPDATE prayer_log l SET halqa_id = p.halqa_id
  FROM profiles p WHERE p.id = l.user_id AND l.halqa_id IS NULL;

ALTER TABLE prayer_log ALTER COLUMN halqa_id SET DEFAULT my_halqa_id();
CREATE INDEX IF NOT EXISTS prayer_log_halqa_idx ON prayer_log(halqa_id);

-- ⚠️ `OR user_id = auth.uid()` IS THE SAME ESCAPE HATCH 156 GAVE `profiles`,
-- and it is here for the same person. An unassigned Nazim has `halqa_id IS
-- NULL`, so `can_see_halqa()` is false for him — without this clause he would
-- lose his own prayer history the moment he handed his halqa over. Your own
-- prayers are always yours; that is the moral core of the feature and it
-- should not depend on where you are posted.
DROP POLICY IF EXISTS halqa_seal ON prayer_log;
CREATE POLICY halqa_seal ON prayer_log AS RESTRICTIVE FOR ALL TO authenticated
  USING (can_see_halqa(halqa_id) OR user_id = auth.uid());

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · Today and yesterday
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE SINGLE MOST IMPORTANT RULE IN THIS PATCH. The insert check was
-- `prayed_on <= CURRENT_DATE` with NO FLOOR — a member could sit down and mark
-- every prayer of the last two years. Harmless while prayers were private and
-- scored nothing. A one-tap route to the top of the board the moment they
-- count, which is what patch 166 makes them do.
--
-- Today plus yesterday forgives a phone left on charge overnight and nothing
-- more. Rows ALREADY LOGGED are untouched — nobody's record is deleted to
-- enforce a rule that did not exist when they wrote it.
DROP POLICY IF EXISTS "prayer_insert_own" ON prayer_log;
CREATE POLICY "prayer_insert_own" ON prayer_log FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid()
              AND prayed_on <= CURRENT_DATE
              AND prayed_on >= CURRENT_DATE - 1);

-- ⚠️ AN UPDATE PATH, WHICH THIS TABLE HAS NEVER HAD, AND ONLY FOR `mode`.
--
-- The app writes with `ON CONFLICT DO NOTHING`, so re-ticking a prayer that is
-- already logged does nothing at all. That was fine when a row meant only
-- "prayed"; now it also carries HOW, and a member who taps "alone" and then
-- reaches the mosque has no way to correct it — his only recourse would be to
-- delete the row and re-add it.
--
-- The window is the same as the insert's. You cannot reach back and re-colour
-- a day you can no longer log.
DROP POLICY IF EXISTS "prayer_update_own_mode" ON prayer_log;
CREATE POLICY "prayer_update_own_mode" ON prayer_log FOR UPDATE TO authenticated
  USING (user_id = auth.uid() AND prayed_on >= CURRENT_DATE - 1)
  WITH CHECK (user_id = auth.uid() AND prayed_on >= CURRENT_DATE - 1);

-- Column-level, so the grant itself refuses a rewrite of the date, the prayer,
-- the owner or the halqa even if a policy were ever loosened.
GRANT UPDATE (mode) ON prayer_log TO authenticated;

-- Deleting is how a mis-tap is undone, and it gets the same floor: an old
-- record is history, not a draft.
DROP POLICY IF EXISTS "prayer_delete_own" ON prayer_log;
CREATE POLICY "prayer_delete_own" ON prayer_log FOR DELETE TO authenticated
  USING (user_id = auth.uid() AND prayed_on >= CURRENT_DATE - 1);

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Who may read a month of somebody's prayers
-- ═══════════════════════════════════════════════════════════════════════════
--
--   the member          his own, always
--   his Circle IC       every member of HIS OWN circle
--   the Nazim           anyone in his halqa
--   anybody else        nothing
--
-- ⚠️ A DEFINER FUNCTION, SO ITS OWN GATE IS THE ONLY GATE — the seal in §2
-- does not apply to it (patch 161's lesson, applied forward rather than
-- retrofitted). Every branch is scoped to the caller's halqa.
CREATE OR REPLACE FUNCTION public.prayer_month(
  p_profile uuid, p_year integer, p_month integer)
RETURNS TABLE (prayed_on date, prayer text, mode text)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_from DATE;
BEGIN
  IF p_month < 1 OR p_month > 12 THEN
    RAISE EXCEPTION 'prayer_month: month % is out of range', p_month
      USING ERRCODE = '22023';
  END IF;
  v_from := make_date(p_year, p_month, 1);

  IF NOT (
    p_profile = auth.uid()
    OR EXISTS (
      SELECT 1 FROM profiles t
       WHERE t.id = p_profile
         AND t.halqa_id IS NOT NULL
         AND t.halqa_id = my_halqa_id()
         AND (
           -- His own circle, and only his own.
           (is_circle_incharge() AND t.circle_id = my_circle_id())
           -- The Nazim of that halqa, seated.
           OR is_nazim_of(my_halqa_id())
         ))
  ) THEN
    RAISE EXCEPTION 'That is not your record to read' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT l.prayed_on, l.prayer, l.mode
    FROM prayer_log l
   WHERE l.user_id = p_profile
     AND l.prayed_on >= v_from
     AND l.prayed_on < v_from + INTERVAL '1 month'
   ORDER BY l.prayed_on, l.prayer;
END;
$fn$;

REVOKE ALL ON FUNCTION public.prayer_month(uuid, integer, integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prayer_month(uuid, integer, integer)
  TO authenticated;

COMMENT ON FUNCTION public.prayer_month(uuid, integer, integer) IS
  'A month of one person''s prayers, for the grid. Readable by that person, by '
  'the In-Charge of the circle he is in, and by his halqa''s Nazim. See '
  'LEADERBOARD.md — this deliberately reverses 99z''s aggregate-only rule.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_member  UUID;
  v_ic      UUID;
  v_other   UUID;
  v_nazim   UUID;
  v_circle  UUID;
  v_n       INT;
  v_ok      BOOLEAN;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id, circle_id INTO v_ic, v_circle FROM profiles
   WHERE is_circle_incharge AND is_active AND circle_id IS NOT NULL LIMIT 1;
  SELECT id INTO v_member FROM profiles
   WHERE circle_id = v_circle AND is_active AND id <> v_ic LIMIT 1;
  -- Somebody in a DIFFERENT circle — the case the In-Charge must be refused.
  SELECT id INTO v_other FROM profiles
   WHERE circle_id IS NOT NULL AND circle_id <> v_circle AND is_active LIMIT 1;

  -- (a) Every existing row kept its meaning and gained a halqa.
  SELECT COUNT(*) INTO v_n FROM prayer_log WHERE halqa_id IS NULL;
  IF v_n = 0 THEN
    RAISE NOTICE 'OK   §2 every prayer row belongs to a halqa';
  ELSE
    RAISE NOTICE 'FAIL §2 % prayer rows have no halqa', v_n;
  END IF;

  SELECT COUNT(*) INTO v_n FROM prayer_log WHERE mode <> 'individual';
  IF v_n = 0 THEN
    RAISE NOTICE 'OK   §1 all % existing rows read as prayed alone',
      (SELECT COUNT(*) FROM prayer_log);
  ELSE
    RAISE NOTICE 'INFO §1 % rows already carry a mode', v_n;
  END IF;

  -- (b) ⚠️ THE BACKFILL DOOR IS SHUT. Asserted by ATTEMPTING the write as the
  --     member himself, under RLS — reading the policy text proves nothing
  --     about what the database accepts.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    INSERT INTO prayer_log (user_id, prayed_on, prayer)
    VALUES (v_member, CURRENT_DATE - 30, 'fajr');
    v_ok := FALSE;
  EXCEPTION WHEN OTHERS THEN
    v_ok := TRUE;
  END;
  RESET ROLE;
  IF v_ok THEN
    RAISE NOTICE 'OK   §3 a prayer 30 days old is refused';
  ELSE
    RAISE NOTICE 'FAIL §3 a member backfilled a month of prayers';
  END IF;

  SET LOCAL ROLE authenticated;
  BEGIN
    INSERT INTO prayer_log (user_id, prayed_on, prayer, mode)
    VALUES (v_member, CURRENT_DATE - 1, 'fajr', 'congregation');
    v_ok := TRUE;
  EXCEPTION WHEN OTHERS THEN
    v_ok := FALSE;
  END;
  RESET ROLE;
  IF v_ok THEN
    RAISE NOTICE 'OK   §3 and yesterday is still allowed';
  ELSE
    RAISE NOTICE 'FAIL §3 yesterday was refused too';
  END IF;
  DELETE FROM prayer_log
   WHERE user_id = v_member AND prayed_on = CURRENT_DATE - 1 AND prayer = 'fajr';

  -- (c) Reading. His own, always.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  BEGIN
    PERFORM * FROM prayer_month(v_member, 2026, 9);
    v_ok := TRUE;
  EXCEPTION WHEN OTHERS THEN v_ok := FALSE;
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   §4 a member reads his own month';
  ELSE
    RAISE NOTICE 'FAIL §4 a member cannot read his own month';
  END IF;

  -- ⚠️ AND NOT A PEER'S. The member branch must not have widened to "anyone
  --    in my circle" while nobody was looking.
  BEGIN
    PERFORM * FROM prayer_month(v_ic, 2026, 9);
    v_ok := FALSE;
  EXCEPTION WHEN OTHERS THEN v_ok := TRUE;
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   §4 and is refused his In-Charge''s';
  ELSE
    RAISE NOTICE 'FAIL §4 a plain member read somebody else''s prayers';
  END IF;

  -- (d) The In-Charge: his own circle yes, another circle no.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_ic)::text, true);
  BEGIN
    PERFORM * FROM prayer_month(v_member, 2026, 9);
    v_ok := TRUE;
  EXCEPTION WHEN OTHERS THEN v_ok := FALSE;
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   §4 the In-Charge reads his own member';
  ELSE
    RAISE NOTICE 'FAIL §4 the In-Charge cannot read his own member';
  END IF;

  IF v_other IS NOT NULL THEN
    BEGIN
      PERFORM * FROM prayer_month(v_other, 2026, 9);
      v_ok := FALSE;
    EXCEPTION WHEN OTHERS THEN v_ok := TRUE;
    END;
    IF v_ok THEN
      RAISE NOTICE 'OK   §4 and is refused another circle''s member';
    ELSE
      RAISE NOTICE 'FAIL §4 an In-Charge read another circle''s member';
    END IF;
  ELSE
    RAISE NOTICE 'INFO §4 no second circle to test the refusal against';
  END IF;

  -- (e) The Nazim reads anyone in his halqa.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  BEGIN
    PERFORM * FROM prayer_month(v_member, 2026, 9);
    v_ok := TRUE;
  EXCEPTION WHEN OTHERS THEN v_ok := FALSE;
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   §4 the Nazim reads anyone in his halqa';
  ELSE
    RAISE NOTICE 'FAIL §4 the Nazim is refused his own halqa';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$verify$;

COMMIT;
