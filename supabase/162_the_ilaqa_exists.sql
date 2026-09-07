-- 162 — STAGE 3a: the tier above the halqas.
--
-- Run AFTER 161. IDEMPOTENT. See HALQA.md.
--
-- ── ⚠️ WITH ONE HALQA THIS PATCH MUST CHANGE NOTHING ────────────────────────
--
-- The same rule stage 1 was held to. No ilaqa exists until a second halqa
-- does, `my_ilaqa_id()` is NULL for every account that exists today, and the
-- widened `can_see_halqa()` therefore answers exactly what it answered before.
-- Any difference at all, on the live single-halqa database, is a bug.
--
-- ── WHERE THE WIDENING GOES ─────────────────────────────────────────────────
--
-- 158 existed for this moment. RESTRICTIVE policies are ANDed with everything,
-- so the Nazim-e-Ilaqa is refused by all 43 seals no matter what he is
-- granted, and every one of them would have had to be rewritten. Because they
-- all ask one function, this patch changes ONE FUNCTION BODY and every seal —
-- including any added later — inherits the new answer.
--
-- ── WHAT THE WIDENING DOES *NOT* DO ─────────────────────────────────────────
--
-- ⚠️ IT DOES NOT GIVE HIM SCREENS. The seal is restrictive; passing it only
-- means the permissive policies get their turn, and those are written around
-- circles, pockets and departments he does not belong to. He sees very little
-- by direct query, and that is deliberate: an oversight role reads AGGREGATES.
-- §5's board is his view of the region, and it is a definer function.
--
-- HALQA.md gives him "a region dashboard and the halqa board" — not a licence
-- to browse another Nazim's members one by one.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · The region
-- ═══════════════════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS ilaqas (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name       TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE ilaqas IS
  'The region. Contains several halqas, and is based in ONE CITY — which is '
  'why org_settings (latitude, longitude, prayer clock) stays global.';

ALTER TABLE halqas   ADD COLUMN IF NOT EXISTS ilaqa_id UUID REFERENCES ilaqas(id);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS ilaqa_id UUID REFERENCES ilaqas(id);

COMMENT ON COLUMN profiles.ilaqa_id IS
  'Set only on the Nazim-e-Ilaqa. He belongs to no halqa — halqa_id is NULL '
  'for him — which is why he needs a column of his own to be placed at all.';

-- ⚠️ HE IS A ROLE, NOT A FLAG, and the constraint has to learn the word.
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_role_check
  CHECK (role = ANY (ARRAY['nazim_ilaqa','nazim','roofka','member','guest']));

-- One head per region, in the shape 159 §1 used for the halqa seat.
CREATE UNIQUE INDEX IF NOT EXISTS profiles_one_head_per_ilaqa
  ON profiles (ilaqa_id)
  WHERE role = 'nazim_ilaqa' AND is_active AND ilaqa_id IS NOT NULL;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · Who he is
-- ═══════════════════════════════════════════════════════════════════════════
CREATE OR REPLACE FUNCTION public.my_ilaqa_id()
RETURNS uuid
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT ilaqa_id FROM profiles
   WHERE id = auth.uid() AND role = 'nazim_ilaqa' AND is_active;
$fn$;

COMMENT ON FUNCTION public.my_ilaqa_id() IS
  'The region this caller HEADS, or NULL. Deliberately not "the region he is '
  'in" — every member is in one, and answering that would widen '
  'can_see_halqa() to the whole region for everybody.';

CREATE OR REPLACE FUNCTION public.is_ilaqa_head()
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$ SELECT my_ilaqa_id() IS NOT NULL; $fn$;

REVOKE ALL ON FUNCTION public.my_ilaqa_id()    FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.is_ilaqa_head()  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_ilaqa_id()   TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_ilaqa_head() TO authenticated;

-- ⚠️ AFTER the function, not beside the table in §1. A policy is parsed when
-- it is created, so naming my_ilaqa_id() up there failed with 42883.
ALTER TABLE ilaqas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "ilaqas_select" ON ilaqas;
CREATE POLICY "ilaqas_select" ON ilaqas FOR SELECT TO authenticated
  USING (id = my_ilaqa_id());
REVOKE ALL ON ilaqas FROM anon;
GRANT SELECT ON ilaqas TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · The one function 158 built for this
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ `my_ilaqa_id()` IS NULL FOR EVERYONE BUT THE HEAD, and `h.ilaqa_id =
-- NULL` is never true, so the added branch is dead for every existing account.
-- That is what makes this safe to land on a live single-halqa database.
--
-- A Zone tier — a collection of ilaqas, which the owner raised as a
-- hypothetical — is one more OR on the same expression. Still no policy, table
-- or column changes.
--
-- ⚠️ THE `COALESCE` IS A BUG FIX, LATENT SINCE 158, AND IT IS NOT COSMETIC.
--
-- `p_halqa = my_halqa_id()` is NULL — not FALSE — whenever the CALLER has no
-- halqa, which is every unassigned Nazim, every fresh registration, and now
-- the region head himself. `NULL OR false` is NULL, so the function returned
-- NULL rather than a boolean.
--
-- Nothing leaked: a RESTRICTIVE policy treats NULL as a refusal, so every seal
-- behaved correctly. What broke is any caller that NEGATES it — `NOT
-- can_see_halqa(x)` was NULL, which an `IF` reads as false, so a check written
-- to prove a halqa is INVISIBLE quietly reported that it was not. Found by
-- 162's rehearsal asserting exactly that, and it is the same shape as every
-- other defect this project has had to hunt: a check that answers confidently
-- and wrongly.
CREATE OR REPLACE FUNCTION public.can_see_halqa(p_halqa uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT COALESCE(
    p_halqa IS NOT NULL
      AND (p_halqa = my_halqa_id()
           OR EXISTS (SELECT 1 FROM halqas h
                       WHERE h.id = p_halqa
                         AND h.ilaqa_id IS NOT NULL
                         AND h.ilaqa_id = my_ilaqa_id())),
    FALSE);
$fn$;

-- He must also be able to READ the halqa rows themselves — their names are
-- the whole of his board.
DROP POLICY IF EXISTS "halqas_select" ON halqas;
CREATE POLICY "halqas_select" ON halqas FOR SELECT TO authenticated
  USING (can_see_halqa(id) OR my_halqa_id() IS NULL);

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Birth, and the head's account
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE ILAQA IS BORN THE MOMENT A SECOND HALQA EXISTS, by either route — a
-- Nazim adding one, or a shifted ex-Nazim founding his own. `found_halqa()` is
-- the only place a halqa is ever made, so it is the only place this has to be.
--
-- Every existing halqa joins it, not just the new one: a region of two is two
-- halqas, not one plus an outsider.
CREATE OR REPLACE FUNCTION public.found_halqa(p_name text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_name  TEXT := NULLIF(BTRIM(p_name), '');
  v_halqa UUID;
  v_ilaqa UUID;
BEGIN
  IF v_name IS NULL THEN
    RAISE EXCEPTION 'A halqa needs a name' USING ERRCODE = '22023';
  END IF;
  IF length(v_name) > 60 THEN
    RAISE EXCEPTION 'That name is too long' USING ERRCODE = '22023';
  END IF;
  -- ⚠️ CASE-INSENSITIVE, THOUGH THE UNIQUE CONSTRAINT IS NOT. The names go
  -- into a picker a stranger uses to find his own halqa; "Paposh" and
  -- "paposh" sitting next to each other there is a trap, not a choice.
  IF EXISTS (SELECT 1 FROM halqas WHERE lower(name) = lower(v_name)) THEN
    RAISE EXCEPTION 'A halqa called % already exists', v_name
      USING ERRCODE = '23505';
  END IF;

  INSERT INTO halqas (name) VALUES (v_name) RETURNING id INTO v_halqa;

  -- The region comes into being with the second halqa.
  IF (SELECT COUNT(*) FROM halqas) >= 2 THEN
    SELECT id INTO v_ilaqa FROM ilaqas ORDER BY created_at LIMIT 1;
    IF v_ilaqa IS NULL THEN
      INSERT INTO ilaqas (name)
      VALUES (COALESCE(NULLIF((SELECT value FROM org_settings
                                WHERE key = 'area_name'), ''), 'Ilaqa'))
      RETURNING id INTO v_ilaqa;
    END IF;
    UPDATE halqas SET ilaqa_id = v_ilaqa WHERE ilaqa_id IS NULL;
  END IF;

  RETURN v_halqa;
END;
$fn$;

REVOKE ALL ON FUNCTION public.found_halqa(text) FROM PUBLIC, anon, authenticated;

-- Does the region exist and lack a head?
--
-- ⚠️ THIS IS A DELIBERATE SOFTENING OF "SHOWN ONCE". HALQA.md says the head's
-- password is generated once and shown once, with no second chance — and that
-- stands, once he exists. But between founding the second halqa and creating
-- his account there is a gap the app can drop a connection in, and a region
-- permanently headless because a request timed out is not a rule anybody
-- meant. While the seat is EMPTY the offer can be made again; the instant it
-- is filled, there is no second chance.
CREATE OR REPLACE FUNCTION public.ilaqa_needs_head()
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT EXISTS (SELECT 1 FROM ilaqas)
     AND NOT EXISTS (SELECT 1 FROM profiles
                      WHERE role = 'nazim_ilaqa' AND is_active);
$fn$;

REVOKE ALL ON FUNCTION public.ilaqa_needs_head() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilaqa_needs_head() TO authenticated;

-- Seat a freshly created account as the head of the region.
--
-- Same shape as `add_nazim`: the app makes the login through an ordinary
-- sign-up on a throwaway client, and this is what turns it into the office.
CREATE OR REPLACE FUNCTION public.seat_ilaqa(p_profile_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_ilaqa UUID;
BEGIN
  -- Only a seated Nazim, and only into a vacancy. Once a head exists nobody
  -- can replace him from here.
  IF NOT is_nazim_of(my_halqa_id()) THEN
    RAISE EXCEPTION 'Only a seated Nazim may do this' USING ERRCODE = '42501';
  END IF;
  IF NOT ilaqa_needs_head() THEN
    RAISE EXCEPTION 'The region already has a head' USING ERRCODE = '42501';
  END IF;

  SELECT id INTO v_ilaqa FROM ilaqas ORDER BY created_at LIMIT 1;

  -- ⚠️ THE SAME SAFETY CATCH AS add_nazim: only an account that belongs
  -- nowhere. Without it this takes any profile id and lifts that person out of
  -- his halqa into the office above it.
  IF NOT EXISTS (SELECT 1 FROM profiles
                  WHERE id = p_profile_id AND halqa_id IS NULL AND is_active) THEN
    RAISE EXCEPTION 'That account is not free to take the office'
      USING ERRCODE = '42501';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET
    role               = 'nazim_ilaqa',
    ilaqa_id           = v_ilaqa,
    halqa_id           = NULL,
    former_halqa_id    = NULL,
    is_circle_incharge = FALSE,
    is_bazm_incharge   = FALSE,
    is_pocket_incharge = FALSE,
    department         = 'general',
    circle_id          = NULL,
    pocket_id          = NULL,
    bazm_id            = NULL
   WHERE id = p_profile_id;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'seat_ilaqa', 'ilaqas', v_ilaqa,
         jsonb_build_object('head', p_profile_id)
    FROM profiles pr WHERE pr.id = auth.uid();

  RETURN v_ilaqa;
END;
$fn$;

REVOKE ALL ON FUNCTION public.seat_ilaqa(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.seat_ilaqa(uuid) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 · The halqa board — his whole view of the region
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE AVERAGE OF A HALQA'S CIRCLES, NOT THE SUM. The owner's decision, and
-- the reason is arithmetic: twelve circles must not outrank three merely for
-- being more numerous.
--
-- ⚠️ AND STRICT PLACEMENT, matching patch 150 and `leaderboard_build_snapshot`
-- exactly. ROW_NUMBER, never RANK, with the tie-breakers spelled out — score,
-- then circle count, then the name — so two halqas level on score still get 1
-- and 2 and the board reads as a placing rather than a joint position.
CREATE OR REPLACE FUNCTION public.ilaqa_halqa_board()
RETURNS TABLE (
  rank_position integer,
  halqa_id      uuid,
  name          text,
  avatar_url    text,
  nazim_name    text,
  circles       integer,
  members       integer,
  score         numeric
)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  WITH mine AS (
    SELECT h.id, h.name, h.avatar_url
      FROM halqas h
     WHERE h.is_active
       AND h.ilaqa_id IS NOT NULL
       AND h.ilaqa_id = my_ilaqa_id()
  ),
  scored AS (
    SELECT
      m.id, m.name, m.avatar_url,
      (SELECT p.full_name FROM profiles p
        WHERE p.role = 'nazim' AND p.is_active AND p.halqa_id = m.id
        LIMIT 1) AS nazim_name,
      (SELECT COUNT(*)::int FROM circles c
        WHERE c.halqa_id = m.id AND c.is_active) AS circles,
      (SELECT COUNT(*)::int FROM profiles p
        WHERE p.halqa_id = m.id AND p.is_active AND p.role <> 'guest') AS members,
      -- NULL, not 0, for a halqa with no ranked circle: an empty halqa has no
      -- score, and calling that nought would place a brand-new one below a
      -- struggling one that has at least been running.
      (SELECT AVG(s.score) FROM leaderboard_circle_scores(
                 EXTRACT(YEAR FROM CURRENT_DATE)::int) s
         JOIN circles c ON c.id = s.circle_id
        WHERE c.halqa_id = m.id AND s.is_ranked) AS score
    FROM mine m
  )
  SELECT
    ROW_NUMBER() OVER (ORDER BY (sc.score IS NULL), sc.score DESC,
                                sc.circles DESC, sc.name)::int,
    sc.id, sc.name, sc.avatar_url, sc.nazim_name,
    sc.circles, sc.members, ROUND(sc.score, 3)
  FROM scored sc
  ORDER BY (sc.score IS NULL), sc.score DESC, sc.circles DESC, sc.name;
$fn$;

REVOKE ALL ON FUNCTION public.ilaqa_halqa_board() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilaqa_halqa_board() TO authenticated;

COMMENT ON FUNCTION public.ilaqa_halqa_board() IS
  'The Nazim-e-Ilaqa''s board: every halqa in his region, ranked on the '
  'AVERAGE of its circles. Empty for everybody else — my_ilaqa_id() is NULL.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §6 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_nazim  UUID;
  v_member UUID;
  v_seen   INT;
BEGIN
  -- (a) ⚠️ THE ONE THAT MATTERS TODAY: nothing changed for anybody.
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;
  SELECT id INTO v_member FROM profiles
   WHERE role NOT IN ('nazim','guest') AND is_active AND circle_id IS NOT NULL
   LIMIT 1;

  IF (SELECT COUNT(*) FROM ilaqas) = 0 THEN
    RAISE NOTICE 'OK   §1 no region exists yet — there is one halqa';
  ELSE
    RAISE NOTICE 'FAIL §1 an ilaqa was created with a single halqa';
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   §3 the Nazim still reads his own five circles';
  ELSE
    RAISE NOTICE 'FAIL §3 the Nazim now reads % circles', v_seen;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   §3 and so does a member';
  ELSE
    RAISE NOTICE 'FAIL §3 a member now reads % circles', v_seen;
  END IF;

  -- (b) Nobody is the head, and the board is empty for everyone.
  IF NOT is_ilaqa_head() AND my_ilaqa_id() IS NULL THEN
    RAISE NOTICE 'OK   §2 no account heads a region';
  ELSE
    RAISE NOTICE 'FAIL §2 somebody already reads as the region head';
  END IF;

  SELECT COUNT(*) INTO v_seen FROM ilaqa_halqa_board();
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   §5 the halqa board is empty for a plain member';
  ELSE
    RAISE NOTICE 'FAIL §5 a member reads % rows of the halqa board', v_seen;
  END IF;

  IF NOT ilaqa_needs_head() THEN
    RAISE NOTICE 'OK   §4 and the app is not offered a head to create';
  ELSE
    RAISE NOTICE 'FAIL §4 the app would offer to create a region head';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$verify$;

COMMIT;
