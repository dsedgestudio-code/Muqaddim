-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99v · REAL ATTENDANCE, ORG-LEVEL PROGRAMMES, THE NAZIM'S WALL
--
-- Four things the owner asked for, all of which were blocked in the SCHEMA
-- rather than in the app:
--
--   1. ATTENDANCE WAS A NUMBER SOMEBODY TYPED. `programs.attendance` is a free
--      INT. The pocket path overwrites it with the marked count; the CIRCLE
--      path let the In-Charge type a figure with nobody named at all. So the
--      headline number and the attendance records could disagree, and on a
--      circle they almost always did — one was typed, the other was empty.
--
--   2. THERE WAS NOWHERE TO PUT THE PEOPLE WHO ARE NOT ON THE APP. The real
--      flow is: tick the people you know, read the running count, then add the
--      ones who came but never registered. There was no column for the second
--      half, so an In-Charge could only fake it by typing a bigger number —
--      which silently destroyed the named marks on the circle path.
--
--   3. THE NAZIM COULD NOT HOLD A PROGRAMME. `programs_one_source` requires
--      circle XOR pocket. An organisation-wide gathering satisfies neither, so
--      the CHECK refused it. `prog_insert` already allowed the Nazim anything;
--      the constraint was the whole blocker.
--
--   4. THE NAZIM HAD NO WALL. `wall_type` is `CHECK IN ('circle','pocket')`.
--
-- ── HOW ATTENDANCE IS DERIVED NOW ─────────────────────────────────────────
--     attendance = (marked attendance_records) + guest_count
--
-- Kept true by TRIGGERS, not by a grant. The obvious alternative — revoke
-- UPDATE on the column and re-grant the rest — is the `profiles` hazard all
-- over again: a column-list GRANT is REPLACED by the next one, so replaying an
-- earlier patch silently drops it (see 99s §3a, and the memory file). A
-- BEFORE trigger that overwrites whatever the client sent cannot be undone by
-- replaying anything, and converges instead of failing.
--
-- ── WHO SEES THE NAZIM'S WALL ─────────────────────────────────────────────
-- Roufka and In-Charges only — the owner's decision. Every In-Charge IS a
-- Roufka (the rank plus a flag), so one `role = 'roofka'` test covers them
-- all, and ordinary members are reached through their own Circle In-Charge.
--
-- Run AFTER 99u_wall_announcements.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §7.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Programmes gain guests, and may belong to the organisation ─────────

ALTER TABLE programs
  ADD COLUMN IF NOT EXISTS guest_count INT NOT NULL DEFAULT 0
    CHECK (guest_count >= 0);

-- Circle XOR pocket XOR NEITHER. The third case is an organisation-wide
-- programme held by the Nazim. Dropped and re-added rather than altered
-- because a CHECK constraint cannot be modified in place.
ALTER TABLE programs DROP CONSTRAINT IF EXISTS programs_one_source;
ALTER TABLE programs ADD CONSTRAINT programs_one_source CHECK (
  (circle_id IS NOT NULL AND pocket_id IS NULL) OR
  (pocket_id IS NOT NULL AND circle_id IS NULL) OR
  (circle_id IS NULL     AND pocket_id IS NULL)
);


-- ── §2. attendance is derived, never typed ─────────────────────────────────
--
-- SECURITY DEFINER on the sync function is load-bearing. Marking attendance is
-- governed by `can_write_program()`, which is WIDER than `prog_update` was —
-- so a Pocket In-Charge marking a programme the Bazm In-Charge logged would
-- have had their own trigger's UPDATE refused by RLS, and the count would
-- silently stop matching the marks. §4 widens `prog_update` to match as well;
-- this is the belt to that braces.

CREATE OR REPLACE FUNCTION program_marked_count(p_program_id UUID)
RETURNS INT AS $$
  SELECT COUNT(*)::INT FROM attendance_records WHERE program_id = p_program_id;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

-- Whatever the client sent for `attendance` is discarded. On INSERT the row's
-- id is already populated — column defaults are applied before BEFORE ROW
-- triggers fire — so the count is simply zero for a brand-new programme.
CREATE OR REPLACE FUNCTION force_program_attendance() RETURNS TRIGGER AS $$
BEGIN
  NEW.attendance := program_marked_count(NEW.id) + COALESCE(NEW.guest_count, 0);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS programs_force_attendance ON programs;
CREATE TRIGGER programs_force_attendance
  BEFORE INSERT OR UPDATE ON programs
  FOR EACH ROW EXECUTE FUNCTION force_program_attendance();

-- Ticking or unticking a name moves the total.
--
-- No recursion: this UPDATEs `programs`, which fires the BEFORE trigger above,
-- which recomputes the same value and writes nothing to `attendance_records`.
CREATE OR REPLACE FUNCTION sync_program_attendance() RETURNS TRIGGER AS $$
DECLARE
  v_program UUID := COALESCE(NEW.program_id, OLD.program_id);
BEGIN
  UPDATE programs
     SET attendance = program_marked_count(v_program) + COALESCE(guest_count, 0)
   WHERE id = v_program;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS attendance_syncs_program ON attendance_records;
CREATE TRIGGER attendance_syncs_program
  AFTER INSERT OR DELETE ON attendance_records
  FOR EACH ROW EXECUTE FUNCTION sync_program_attendance();

-- ⚠️ ONE-OFF RECONCILIATION. Every programme logged before this file ran has a
-- typed `attendance` that owes nothing to its marks. Left alone, a circle
-- programme would keep reporting the number somebody entered while the
-- attendance screen showed a different roster — the exact contradiction this
-- patch exists to remove.
--
-- The typed figure is NOT thrown away: on a row with no marks it is preserved
-- as `guest_count`, because for the old circle path that number WAS a
-- headcount of people nobody named. On a row that does have marks, the marks
-- are the better record and the surplus becomes guests.
UPDATE programs p
   SET guest_count = GREATEST(p.attendance - program_marked_count(p.id), 0)
 WHERE p.guest_count = 0
   AND p.attendance > program_marked_count(p.id);

-- Then let the BEFORE trigger restate every total from its parts.
UPDATE programs SET guest_count = guest_count;


-- ── §3. The wall gains an organisation scope, and can announce a programme ─

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_wall_type_check;
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_wall_type_check
  CHECK (wall_type IN ('circle', 'pocket', 'org'));

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_one_scope;
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_one_scope CHECK (
  (wall_type = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL) OR
  (wall_type = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL) OR
  (wall_type = 'org'    AND circle_id IS NULL     AND pocket_id IS NULL)
);

-- The link that makes "10 said they were coming, 5 came" answerable.
--
-- The FK lives on the POST, not on the programme: a post can exist without a
-- programme (an ordinary announcement) but a programme announced twice would
-- need two posts, and the optional side is where a nullable FK belongs.
--
-- ON DELETE SET NULL, never CASCADE. Deleting a programme must not silently
-- remove the announcement people already answered — the post becomes an
-- ordinary one and the answers stand.
ALTER TABLE wall_posts
  ADD COLUMN IF NOT EXISTS program_id UUID REFERENCES programs(id)
    ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_wall_posts_program ON wall_posts(program_id);


-- ── §4. Policies ───────────────────────────────────────────────────────────

-- Who may READ the org wall. Roufka and above; every In-Charge holds the
-- Roufka rank plus a flag, so the rank alone covers them.
DROP POLICY IF EXISTS "wall_select_org" ON wall_posts;
CREATE POLICY "wall_select_org" ON wall_posts FOR SELECT
  USING (wall_type = 'org' AND (
    is_nazim() OR EXISTS (
      SELECT 1 FROM profiles
       WHERE id = auth.uid() AND role = 'roofka' AND is_active)
  ));

-- Posting. The circle and pocket branches are carried over verbatim from
-- 99u §3 — DROP + CREATE replaces the WHOLE expression, so anything left out
-- here is revoked rather than inherited.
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
-- Note: the org branch needs no clause of its own. `is_nazim()` already
-- permits it, and nobody else may write an org post at all.

-- ⚠️ WIDENED FROM `logged_by = auth.uid()` TO `can_write_program()`.
--
-- Setting `guest_count` is an UPDATE on `programs`, but MARKING attendance is
-- governed by `can_write_program()` — and the two sets were not the same. A
-- Pocket In-Charge could tick names on a programme the Bazm In-Charge logged,
-- yet could not record the guests who came to it. Same act, two answers.
--
-- This does not widen anything outside that: `can_write_program()` is the
-- In-Charge of the scope the programme belongs to, or the Nazim.
DROP POLICY IF EXISTS "prog_update" ON programs;
CREATE POLICY "prog_update" ON programs FOR UPDATE
  USING (can_write_program(id))
  WITH CHECK (can_write_program(id));

-- A member should see the org-wide programme they were invited to, the same
-- way they already see their own circle's. Without this the Nazim's gathering
-- is invisible to everyone it is for.
DROP POLICY IF EXISTS "prog_select_org" ON programs;
CREATE POLICY "prog_select_org" ON programs FOR SELECT
  USING (circle_id IS NULL AND pocket_id IS NULL AND auth.uid() IS NOT NULL);


-- ── §5. Notifying an org post ──────────────────────────────────────────────
-- Extends 99u §5 with the third scope. Same reasoning throughout: SECURITY
-- DEFINER because `notify_user` is revoked from `authenticated`; set-based so
-- one statement covers the whole audience; `profiles` only, so dormant
-- `org_members` are excluded by construction; never the author.
CREATE OR REPLACE FUNCTION trigger_wall_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who   TEXT;
  v_where TEXT;
BEGIN
  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.posted_by;

  IF NEW.wall_type = 'circle' THEN
    SELECT name INTO v_where FROM circles WHERE id = NEW.circle_id;
  ELSIF NEW.wall_type = 'pocket' THEN
    SELECT name INTO v_where FROM pockets WHERE id = NEW.pocket_id;
  ELSE
    v_where := 'Jamiyat';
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
         jsonb_build_object('post_id',    NEW.id,
                            'wall_type',  NEW.wall_type,
                            'asks_rsvp',  NEW.asks_rsvp,
                            'program_id', NEW.program_id)
    FROM profiles p
   WHERE p.is_active
     AND p.id <> NEW.posted_by
     AND ((NEW.wall_type = 'circle' AND p.circle_id = NEW.circle_id)
       OR (NEW.wall_type = 'pocket' AND p.pocket_id = NEW.pocket_id)
       -- Matches `wall_select_org`: telling somebody about a post they cannot
       -- open is worse than not telling them.
       OR (NEW.wall_type = 'org'    AND p.role = 'roofka'));

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ── §6. Who said they were coming ──────────────────────────────────────────
--
-- The attendance screen's pre-tick list. Joined here rather than assembled in
-- Dart because the client would otherwise need `wall_posts` and
-- `wall_post_responses` and the join key, three round trips to answer one
-- question.
--
-- security_invoker = true — the caller's RLS narrows it, so an In-Charge sees
-- the answers on their own programmes and nobody else's.
DROP VIEW IF EXISTS program_rsvps;
CREATE VIEW program_rsvps WITH (security_invoker = true) AS
SELECT w.program_id,
       r.user_id,
       r.response,
       p.full_name
FROM wall_posts w
JOIN wall_post_responses r ON r.post_id = w.id
JOIN profiles p            ON p.id = r.user_id
WHERE w.program_id IS NOT NULL;

GRANT SELECT ON program_rsvps TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §7. VERIFICATION — every `status` column must read OK
--
-- Catalog queries wherever possible. The two that do read real tables
-- (`programs`, `wall_posts`) both pre-date this file, so neither can abort the
-- script the way 99r's cross-check against a missing view did.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'guest_count column' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema='public' AND table_name='programs'
  AND column_name='guest_count';

SELECT 'wall_posts.program_id' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema='public' AND table_name='wall_posts'
  AND column_name='program_id';

-- An organisation-wide programme must now be storable. If this says FAIL the
-- old two-way constraint is still in place and the Nazim still cannot hold one.
SELECT 'org programmes allowed' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%IS NULL AND%IS NULL%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint
WHERE conrelid='programs'::regclass AND conname='programs_one_source';

SELECT 'org wall type allowed' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%org%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint
WHERE conrelid='wall_posts'::regclass AND conname='wall_posts_wall_type_check';

SELECT 'both attendance triggers' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgname IN ('programs_force_attendance', 'attendance_syncs_program');

-- The BEFORE trigger must fire on INSERT **and** UPDATE. On UPDATE only, a
-- newly logged programme would keep whatever figure the client sent.
SELECT 'force trigger covers insert and update' AS check,
       CASE WHEN (tgtype & 4) > 0 AND (tgtype & 16) > 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid='programs'::regclass AND tgname='programs_force_attendance';

-- THE ONE THIS FILE EXISTS FOR. After the reconciliation in §2 there must be
-- no programme whose headline number disagrees with its own parts.
SELECT 'attendance = marked + guests' AS check,
       COUNT(*) AS mismatched,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a typed figure survived reconciliation' END AS status
FROM programs p
WHERE p.attendance <> program_marked_count(p.id) + p.guest_count;

SELECT 'prog_update uses can_write_program' AS check,
       CASE WHEN pg_get_expr(polqual, polrelid) LIKE '%can_write_program%'
            THEN 'OK'
            ELSE 'FAIL — guests and marks have different owners' END AS status
FROM pg_policy
WHERE polrelid='programs'::regclass AND polname='prog_update';

SELECT 'org wall select policy' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid='wall_posts'::regclass AND polname='wall_select_org';

-- It must NOT be readable by ordinary members — the owner's decision.
SELECT 'org wall excludes plain members' AS check,
       CASE WHEN pg_get_expr(polqual, polrelid) LIKE '%roofka%'
            THEN 'OK' ELSE 'FAIL — every member can read it' END AS status
FROM pg_policy
WHERE polrelid='wall_posts'::regclass AND polname='wall_select_org';

-- 99u's narrowing must have survived being rewritten here.
SELECT 'pocket wall still In-Charge only' AS check,
       CASE WHEN pg_get_expr(polwithcheck, polrelid) NOT LIKE '%org_members%'
             AND pg_get_expr(polwithcheck, polrelid)
                 LIKE '%is_pocket_incharge() AND pocket_id = my_pocket_id()%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid='wall_posts'::regclass AND polname='wall_insert';

SELECT 'program_rsvps is security_invoker' AS check,
       CASE WHEN 'security_invoker=true' = ANY(reloptions)
            THEN 'OK' ELSE 'FAIL — leaks every programme''s answers' END
         AS status
FROM pg_class WHERE oid='program_rsvps'::regclass;

-- Informational: what the reconciliation did. A large `guests` on an old
-- circle programme is expected — that column is where its typed headcount went.
SELECT 'programmes by scope' AS check,
       CASE WHEN circle_id IS NOT NULL THEN 'circle'
            WHEN pocket_id IS NOT NULL THEN 'pocket'
            ELSE 'org' END AS scope,
       COUNT(*) AS programmes,
       SUM(guest_count) AS guests,
       'INFO' AS status
FROM programs GROUP BY 2 ORDER BY 3 DESC;
