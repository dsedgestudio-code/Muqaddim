-- 159 — STAGE 2a: founding a halqa, and the seat changing hands.
--
-- Run AFTER 158. IDEMPOTENT. See HALQA.md.
--
-- ── THE SEAT IS NOT A COLUMN, AND THAT IS A DECISION ────────────────────────
--
-- HALQA.md splits RANK from SEAT: `role = 'nazim'` is held until removed,
-- running a halqa is held separately. The obvious implementation is
-- `halqas.nazim_id`, and this patch deliberately does not add one.
--
-- The seat is already expressible: it is `(role = 'nazim', halqa_id = X)`, the
-- exact pair `is_nazim_of()` has asked since 153, and the exact pair all 71
-- sealed policies were rewritten against in 155. A second copy of that fact in
-- `halqas.nazim_id` would be one more thing to keep true on every handover,
-- and the two would disagree the first time one write in a pair failed.
--
-- ⚠️ WHAT IT NEEDS INSTEAD IS THE CONSTRAINT THAT MAKES IT A SEAT: at most one
-- of them per halqa. Without that, "the Nazim of this halqa" is a question
-- with two answers and `nazim_id()` picks the older one by luck. §1 adds it.
--
-- ── WHAT AN UNASSIGNED NAZIM LOOKS LIKE ─────────────────────────────────────
--
--   role = 'nazim' AND halqa_id IS NULL
--
-- which is what 153 said the nullable column was for, what 156's `id =
-- auth.uid()` escape hatch on the profiles seal was written for, and what the
-- waiting screen exists for. He fails `is_nazim_of()` for every halqa, which
-- is correct: he runs nothing.
--
-- `former_halqa_id` remembers where he came from, because the waiting screen
-- asks "still in this halqa, or shifted?" and neither the app nor he can
-- answer the first half of that question once his halqa is NULL.
--
-- ── AND THE ANSWER TO THAT QUESTION ─────────────────────────────────────────
--
--   still here → he becomes a Rufqa in his old halqa. THE RANK GOES.
--   shifted    → he founds a new halqa and takes its seat. THE RANK STAYS.
--
-- ⚠️ THE FIRST OF THOSE IS A READING, NOT A TRANSCRIPTION. HALQA.md says he
-- "joins that halqa as a Rufqa" and also "keeps the Nazim rank on his record".
-- Both cannot hold: a rank-holding Nazim sitting in a halqa somebody else runs
-- is a second `role = 'nazim'` in that halqa, which is precisely what §1
-- forbids and precisely what would make `is_nazim_of()` hand him his
-- successor's data. Between the two sentences the seal wins. He becomes a
-- Rufqa; the shield was already only the seat's (HALQA.md, "The insignia"), so
-- nothing visible changes for him either way.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · One seat per halqa
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE WHOLE MODEL RESTS ON THIS. Every policy sealed in 155 reads
-- `is_nazim_of(halqa_id)`, which is EXISTS-shaped and therefore true for
-- ANY row matching (nazim, this halqa). Two of them and both hold the halqa's
-- authority, with nothing anywhere saying which is in charge.
CREATE UNIQUE INDEX IF NOT EXISTS profiles_one_nazim_per_halqa
  ON profiles (halqa_id)
  WHERE role = 'nazim' AND is_active AND halqa_id IS NOT NULL;

-- Where an unassigned Nazim was, so the waiting screen can offer to put him
-- back. NULL for everybody who has never held a seat.
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS former_halqa_id UUID
  REFERENCES halqas(id);

COMMENT ON COLUMN profiles.former_halqa_id IS
  'The halqa an unassigned Nazim handed over, so "still here?" can be asked. '
  'Cleared the moment he answers.';

-- ⚠️ `halqa_id` WAS NOT A PRIVILEGE FIELD AND IT IS NOW THE BIGGEST ONE.
--
-- `profiles_guard_privileges` is the backstop that says role, the In-Charge
-- flags and the scope columns move only through a role function. 153 added
-- `halqa_id` without adding it to that list, so the one column that decides
-- WHICH ORGANISATION YOU ARE IN was the one column the backstop did not name.
--
-- Nothing could reach it — `authenticated` holds UPDATE on exactly
-- (full_name, phone, avatar_url), so the column grant refused it first. That
-- is one layer, not two, and this trigger exists precisely because one layer
-- was judged not enough for the fields beneath it.
CREATE OR REPLACE FUNCTION public.guard_profile_privileges()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
BEGIN
  IF COALESCE(current_setting('muqaddim.privileged_op', true), 'off') = 'on' THEN
    RETURN NEW;
  END IF;

  IF NEW.id                 IS DISTINCT FROM OLD.id
  OR NEW.role               IS DISTINCT FROM OLD.role
  OR NEW.is_active          IS DISTINCT FROM OLD.is_active
  OR NEW.is_circle_incharge IS DISTINCT FROM OLD.is_circle_incharge
  OR NEW.is_bazm_incharge   IS DISTINCT FROM OLD.is_bazm_incharge
  OR NEW.is_pocket_incharge IS DISTINCT FROM OLD.is_pocket_incharge
  OR NEW.department         IS DISTINCT FROM OLD.department
  OR NEW.circle_id          IS DISTINCT FROM OLD.circle_id
  OR NEW.pocket_id          IS DISTINCT FROM OLD.pocket_id
  OR NEW.handover_until     IS DISTINCT FROM OLD.handover_until
  OR NEW.halqa_id           IS DISTINCT FROM OLD.halqa_id
  OR NEW.former_halqa_id    IS DISTINCT FROM OLD.former_halqa_id
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via a role function';
  END IF;
  RETURN NEW;
END;
$fn$;

DROP TRIGGER IF EXISTS profiles_guard_privileges ON profiles;
CREATE TRIGGER profiles_guard_privileges
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION guard_profile_privileges();

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · `nazim_id()` becomes halqa-scoped
-- ═══════════════════════════════════════════════════════════════════════════
--
-- 152 answers "who is the Nazim" for the insignia, and its answer was
-- org-wide because there was one organisation. Left alone it would draw
-- another halqa's Nazim's shield on a name in yours — or nobody's, depending
-- which row `ORDER BY created_at` reached first.
--
-- ⚠️ AND IT IS THE SEAT'S MARK, NOT THE RANK'S (HALQA.md, "The insignia").
-- `halqa_id = my_halqa_id()` is what makes that true: an unassigned Nazim has
-- a NULL halqa, matches nobody's, and wears nothing.
CREATE OR REPLACE FUNCTION public.nazim_id()
RETURNS uuid
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT id FROM profiles
   WHERE auth.uid() IS NOT NULL
     AND role = 'nazim'
     AND is_active
     AND halqa_id IS NOT NULL
     AND halqa_id = my_halqa_id()
   ORDER BY created_at
   LIMIT 1;
$fn$;

COMMENT ON FUNCTION public.nazim_id() IS
  'The profile id of the Nazim SEATED IN THE CALLER''S HALQA, for the office '
  'insignia. NULL in a vacant halqa, and NULL for an unassigned Nazim, who '
  'holds the rank and wears no shield.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · Founding a halqa
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Internal. Neither of the two actions below lets a caller name a halqa
-- without also placing somebody in it, so this is never granted on its own.
CREATE OR REPLACE FUNCTION public.found_halqa(p_name text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_name  TEXT := NULLIF(BTRIM(p_name), '');
  v_halqa UUID;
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
  RETURN v_halqa;
END;
$fn$;

REVOKE ALL ON FUNCTION public.found_halqa(text) FROM PUBLIC, anon, authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Action one — add a Nazim, which founds his halqa
-- ═══════════════════════════════════════════════════════════════════════════
--
-- The account itself is made by the app through an ordinary sign-up on a
-- throwaway client, so no service-role key goes near a phone. What arrives
-- here is a profile that `handle_new_user()` has already created as a Rufqa
-- with NO HALQA, and this is what turns it into a Nazim with one.
--
-- ⚠️ `halqa_id IS NULL` IS THE SAFETY CATCH, NOT A TIDINESS CHECK. Without it
-- this function takes any profile id and moves that person out of his halqa
-- into a new one — a Nazim could empty his own circle, or reach into another
-- halqa entirely, since a definer function does not see the seal. The only
-- profiles it will accept are the ones that belong nowhere yet.
CREATE OR REPLACE FUNCTION public.add_nazim(p_profile_id uuid, p_halqa_name text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_halqa UUID;
  v_name  TEXT;
BEGIN
  IF NOT is_nazim_of(my_halqa_id()) THEN
    RAISE EXCEPTION 'Only a seated Nazim may add another' USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_name FROM profiles
   WHERE id = p_profile_id AND halqa_id IS NULL AND is_active;
  IF v_name IS NULL THEN
    RAISE EXCEPTION 'That account is not free to be given a halqa'
      USING ERRCODE = '42501';
  END IF;

  v_halqa := found_halqa(p_halqa_name);

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET
    role               = 'nazim',
    halqa_id           = v_halqa,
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
  SELECT auth.uid(), pr.full_name, 'add_nazim', 'halqas', v_halqa,
         jsonb_build_object('halqa', p_halqa_name, 'nazim', v_name)
    FROM profiles pr WHERE pr.id = auth.uid();

  RETURN v_halqa;
END;
$fn$;

REVOKE ALL ON FUNCTION public.add_nazim(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_nazim(uuid, text) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 · Who may receive the seat
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THIS FUNCTION EXISTS BECAUSE THE SEAL HIDES HALF THE ANSWER. An
-- unassigned Nazim has `halqa_id IS NULL`, and the profiles seal is
-- `can_see_halqa(halqa_id) OR id = auth.uid()` — NULL is not visible to
-- anybody. So a plain query for "Rufqa in my halqa, or unassigned Nazims"
-- returns the first half and silently drops the second, and the handover
-- screen would offer a list that quietly excludes the very people the design
-- put in it. Same shape as 152: a client-side check confidently wrong.
CREATE OR REPLACE FUNCTION public.eligible_successors()
RETURNS TABLE (id uuid, full_name text, role text, avatar_url text)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT p.id, p.full_name, p.role, p.avatar_url
    FROM profiles p
   WHERE is_nazim_of(my_halqa_id())
     AND p.is_active
     AND p.id <> auth.uid()
     AND (
           -- A Rufqa of his own halqa.
           (p.role = 'roofka' AND p.halqa_id = my_halqa_id())
           -- Or a Nazim between seats, wherever in the region he is.
        OR (p.role = 'nazim'  AND p.halqa_id IS NULL)
         )
   ORDER BY p.role DESC, p.full_name;
$fn$;

REVOKE ALL ON FUNCTION public.eligible_successors() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.eligible_successors() TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §6 · Action two — hand over the seat
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE OUTGOING MAN IS CLEARED FIRST, AND THE ORDER IS LOAD-BEARING. §1
-- allows one seated Nazim per halqa, so setting the successor while the
-- incumbent still holds it raises a unique violation and the whole handover
-- rolls back — correct, but it would read as a mysterious failure rather than
-- as a handover.
CREATE OR REPLACE FUNCTION public.hand_over_seat(p_to_profile uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_halqa UUID := my_halqa_id();
  v_to    TEXT;
BEGIN
  IF NOT is_nazim_of(v_halqa) THEN
    RAISE EXCEPTION 'Only the seated Nazim may hand over his halqa'
      USING ERRCODE = '42501';
  END IF;

  SELECT s.full_name INTO v_to FROM eligible_successors() s
   WHERE s.id = p_to_profile;
  IF v_to IS NULL THEN
    RAISE EXCEPTION 'That person cannot take the seat' USING ERRCODE = '42501';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- Out: keeps the rank, loses the halqa, and is remembered where he was.
  UPDATE profiles SET halqa_id = NULL, former_halqa_id = v_halqa
   WHERE id = auth.uid();

  -- In: the rank and the seat, and no responsibility beneath it — a Nazim
  -- runs the halqa, not a circle inside it.
  UPDATE profiles SET
    role               = 'nazim',
    halqa_id           = v_halqa,
    former_halqa_id    = NULL,
    is_circle_incharge = FALSE,
    is_bazm_incharge   = FALSE,
    is_pocket_incharge = FALSE,
    department         = 'general',
    circle_id          = NULL,
    pocket_id          = NULL,
    bazm_id            = NULL
   WHERE id = p_to_profile;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'hand_over_seat', 'halqas', v_halqa,
         jsonb_build_object('to', v_to)
    FROM profiles pr WHERE pr.id = auth.uid();
END;
$fn$;

REVOKE ALL ON FUNCTION public.hand_over_seat(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hand_over_seat(uuid) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §7 · The unassigned Nazim answers
-- ═══════════════════════════════════════════════════════════════════════════
CREATE OR REPLACE FUNCTION public.settle_seat(
  p_still_here boolean,
  p_new_halqa_name text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_former UUID;
  v_halqa  UUID;
BEGIN
  SELECT former_halqa_id INTO v_former FROM profiles
   WHERE id = auth.uid() AND role = 'nazim' AND halqa_id IS NULL AND is_active;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Only a Nazim between seats answers this'
      USING ERRCODE = '42501';
  END IF;

  IF p_still_here THEN
    IF v_former IS NULL THEN
      RAISE EXCEPTION 'There is no halqa to stay in' USING ERRCODE = '22023';
    END IF;
    v_halqa := v_former;

    PERFORM set_config('muqaddim.privileged_op', 'on', true);

    -- ⚠️ ONE STATEMENT, AND IT HAS TO BE ONE STATEMENT.
    --
    -- THE RANK GOES HERE. Two Nazims in one halqa is what §1 forbids and what
    -- would hand him his successor's data through every policy 155 sealed. He
    -- is a Rufqa under the new Nazim, with no responsibility until that Nazim
    -- gives him one.
    --
    -- Splitting it in either direction breaks something:
    --
    --   halqa first → for one statement he is a NAZIM in a halqa that already
    --     has one, and `profiles_one_nazim_per_halqa` rejects it. (Observed,
    --     not predicted: the first draft did exactly this.)
    --
    --   rank first  → becoming a Rufqa fires `trg_sync_roofka_into_zaati`,
    --     which INSERTs his `finance_members` row, and that table's `halqa_id`
    --     DEFAULTs to `my_halqa_id()` — read from this very profile, still
    --     NULL at that point. The row would be born outside every halqa,
    --     sealed away from everyone including him, and indistinguishable from
    --     a Rufqa Finance had simply never entered.
    --
    -- Together, the AFTER trigger sees the row it is reacting to.
    UPDATE profiles SET role = 'roofka', halqa_id = v_halqa,
                        former_halqa_id = NULL
     WHERE id = auth.uid();

    PERFORM set_config('muqaddim.privileged_op', 'off', true);
  ELSE
    v_halqa := found_halqa(p_new_halqa_name);

    PERFORM set_config('muqaddim.privileged_op', 'on', true);
    UPDATE profiles SET halqa_id = v_halqa, former_halqa_id = NULL
     WHERE id = auth.uid();
    PERFORM set_config('muqaddim.privileged_op', 'off', true);
  END IF;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'settle_seat', 'halqas', v_halqa,
         jsonb_build_object('still_here', p_still_here)
    FROM profiles pr WHERE pr.id = auth.uid();
END;
$fn$;

REVOKE ALL ON FUNCTION public.settle_seat(boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.settle_seat(boolean, text) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §8 · A halqa's own name and picture
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE READ POLICY NARROWS, AND REGISTRATION IS WHY IT DOES NOT NARROW TO
-- ONE. 153 let anyone signed in read every halqa, which contradicts "a Nazim
-- cannot tell another halqa exists". But a stranger picks his halqa before he
-- picks a circle, and by then he is signed in with no halqa of his own.
--
-- So: your own halqa, or all of them while you have none. `can_see_halqa()` is
-- asked rather than compared, so the Nazim-e-Ilaqa inherits this in stage 3
-- along with the 43 seals.
DROP POLICY IF EXISTS "halqas_select" ON halqas;
CREATE POLICY "halqas_select" ON halqas FOR SELECT TO authenticated
  USING (can_see_halqa(id) OR my_halqa_id() IS NULL);

DROP POLICY IF EXISTS "halqas_update_own" ON halqas;
CREATE POLICY "halqas_update_own" ON halqas FOR UPDATE TO authenticated
  USING (is_nazim_of(id)) WITH CHECK (is_nazim_of(id));

-- Name and picture only. `is_active` is not the Nazim's to switch, and nothing
-- in stage 2 removes a halqa.
GRANT UPDATE (name, avatar_url) ON halqas TO authenticated;

COMMIT;
