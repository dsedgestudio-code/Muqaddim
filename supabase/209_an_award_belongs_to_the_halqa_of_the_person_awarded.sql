-- 209 — AN AWARD BELONGS TO THE HALQA OF THE PERSON AWARDED.
--
-- ── ⚠️ THE DEFECT, AND WHY IT IS A CLASS RATHER THAN A BUG ────────────────
--
-- 46 tables declare `halqa_id uuid NOT NULL DEFAULT my_halqa_id()`. That
-- default reads the CALLER. For a row the caller is creating inside his own
-- halqa that is exactly right — a budget he sets, a month he closes, a join
-- request he approves. For a row ABOUT SOMEBODY ELSE it is merely usually
-- right, and it is wrong in two ways:
--
--   · under pg_cron there is no caller, `my_halqa_id()` is NULL, and the
--     insert violates NOT NULL — which aborted the nightly leaderboard job
--     (204) and would have aborted the year-boundary title (208)
--   · where the caller and the subject are in different halqas, the row is
--     filed under the wrong tenant, silently
--
-- A sweep after 208 found ten inserts still relying on the default. Five are
-- caller-acts where the caller IS the subject's halqa and the default is
-- correct by construction; they are listed in §3 with that reasoning, and are
-- deliberately not changed. The other five write rows ABOUT a person:
--
--     award_achievement            -> member_achievements
--     award_prayer_achievements    -> member_achievements
--     award_rudad_achievements     -> member_achievements
--     award_library_achievements   -> member_achievements
--     recalculate_engagement       -> member_engagement
--
-- ── ⚠️ FIXED WITH A TRIGGER, NOT FIVE REWRITES ───────────────────────────
--
-- Both tables are keyed by (entity_type, entity_id) — the row already says who
-- it is about. So the halqa can be DERIVED rather than passed, and deriving it
-- once at the table closes the hole for the five functions that exist and for
-- every future one that forgets. Rewriting five function bodies would fix
-- today's five and leave the trap armed.
--
-- The trigger only fills a NULL. An explicit `halqa_id` — 204's and 208's
-- inserts, which name it — passes through untouched.
--
-- ⚠️ `award_library_achievements` IS THE ONE THAT WAS ACTUALLY WRONG, not just
-- fragile. The library is cross-tenant by the owner's rule, so a librarian
-- issuing a book to a reader in another halqa stamped that reader's Bookworm
-- with the LIBRARIAN's halqa. It awards `auth.uid()` today, which hides it;
-- the derivation removes the assumption rather than relying on it holding.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  DERIVE THE HALQA FROM THE SUBJECT
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.fill_halqa_from_entity()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  -- Already stated by the caller — 204 and 208 name it. Leave it alone.
  IF NEW.halqa_id IS NOT NULL THEN
    RETURN NEW;
  END IF;

  IF NEW.entity_type = 'profile' THEN
    SELECT p.halqa_id INTO NEW.halqa_id
      FROM profiles p WHERE p.id = NEW.entity_id;
  ELSIF NEW.entity_type = 'org_member' THEN
    SELECT om.halqa_id INTO NEW.halqa_id
      FROM org_members om WHERE om.id = NEW.entity_id;
  END IF;

  -- ⚠️ THE FALLBACK IS THE OLD BEHAVIOUR, NOT AN ERROR. A profile with no
  -- halqa — a guest, a Nazim between seats — can still earn a prayer streak,
  -- and refusing the row would turn logging a prayer into a failure. The
  -- caller's halqa is the same answer the column default gave, so this is
  -- never worse than what it replaces.
  IF NEW.halqa_id IS NULL THEN
    NEW.halqa_id := my_halqa_id();
  END IF;

  RETURN NEW;
END;
$function$;

-- ⚠️ THE DEFAULT HAS TO GO, AND THE FIRST DRAFT OF THIS PATCH DID NOT REMOVE
-- IT. A column DEFAULT is applied BEFORE a BEFORE-INSERT trigger runs, so
-- `NEW.halqa_id` was never NULL — it already held `my_halqa_id()` — and the
-- trigger's "already stated, leave it alone" branch passed the caller's halqa
-- straight through. The dry run caught it: the cross-tenant case still failed
-- WITH the patch applied while the no-session case passed, which is exactly
-- the signature of a guard that only ever sees a filled value.
--
-- With the default gone, NULL means "nobody said", which is the question the
-- trigger exists to answer. An explicit halqa_id still wins.
ALTER TABLE member_achievements ALTER COLUMN halqa_id DROP DEFAULT;
ALTER TABLE member_engagement   ALTER COLUMN halqa_id DROP DEFAULT;

DROP TRIGGER IF EXISTS trg_achievement_halqa ON member_achievements;
CREATE TRIGGER trg_achievement_halqa
  BEFORE INSERT ON member_achievements
  FOR EACH ROW EXECUTE FUNCTION fill_halqa_from_entity();

DROP TRIGGER IF EXISTS trg_engagement_halqa ON member_engagement;
CREATE TRIGGER trg_engagement_halqa
  BEFORE INSERT ON member_engagement
  FOR EACH ROW EXECUTE FUNCTION fill_halqa_from_entity();


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  ANY ROW ALREADY FILED UNDER THE WRONG HALQA
-- ═══════════════════════════════════════════════════════════════════════════

-- Only rows whose subject disagrees with the row. On the live database this
-- matches nothing — there is one halqa — and it is here so that re-running
-- this patch after the pilot repairs whatever the pilot produced.
UPDATE member_achievements a
   SET halqa_id = p.halqa_id
  FROM profiles p
 WHERE a.entity_type = 'profile' AND p.id = a.entity_id
   AND p.halqa_id IS NOT NULL AND a.halqa_id IS DISTINCT FROM p.halqa_id;

UPDATE member_engagement e
   SET halqa_id = p.halqa_id
  FROM profiles p
 WHERE e.entity_type = 'profile' AND p.id = e.entity_id
   AND p.halqa_id IS NOT NULL AND e.halqa_id IS DISTINCT FROM p.halqa_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE FIVE THAT ARE LEFT ALONE, AND WHY
-- ═══════════════════════════════════════════════════════════════════════════
--
--   set_budget                 -> budgets
--   close_month                -> month_closes
--   request_budget_extension   -> budget_extension_requests
--   redirect_markaz_expense    -> markaz_submissions
--   approve_join_request       -> org_members
--
-- Every one is an act the caller performs INSIDE his own halqa: a Nazim sets a
-- ceiling for his own circles, Finance closes its own month, a Circle
-- In-Charge admits somebody to his own circle. The caller's halqa is the
-- subject's halqa by construction, so `my_halqa_id()` is not a shortcut here —
-- it is the correct expression.
--
-- Their one exposure is the NULL-under-cron case, and none of the five is
-- reachable from pg_cron: the three scheduled jobs are the leaderboard
-- snapshot, the Rudad reminder and the Rudad sweep. If any of these ever gains
-- a scheduled caller, it needs the same treatment 204 and 208 got — name the
-- column — and the guard below is what will say so.


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE v_n INT;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger
                  WHERE tgrelid='member_achievements'::regclass
                    AND tgname='trg_achievement_halqa')
     OR NOT EXISTS (SELECT 1 FROM pg_trigger
                     WHERE tgrelid='member_engagement'::regclass
                       AND tgname='trg_engagement_halqa') THEN
    RAISE EXCEPTION 'FAIL  §4 an entity table is not deriving its halqa';
  END IF;
  RAISE NOTICE 'OK    §4 both entity tables derive halqa from the subject';

  SELECT count(*) INTO v_n FROM member_achievements a
    JOIN profiles p ON p.id = a.entity_id AND a.entity_type='profile'
   WHERE p.halqa_id IS NOT NULL AND a.halqa_id IS DISTINCT FROM p.halqa_id;
  IF v_n <> 0 THEN
    RAISE EXCEPTION 'FAIL  §4 % achievement(s) are filed under a halqa that '
                    'is not the earner''s', v_n;
  END IF;
  RAISE NOTICE 'OK    §4 every award sits in its earner''s halqa';

  -- ⚠️ THE SCHEDULED JOBS, LISTED SO A NEW ONE IS NOTICED. §3 rests on none
  -- of the five caller-act functions being reachable without a session. If a
  -- fourth cron job appears, this says so rather than letting it discover the
  -- NOT NULL at 3am.
  BEGIN
    SELECT count(*) INTO v_n FROM cron.job;
    IF v_n <> 3 THEN
      RAISE WARNING 'CHECK §4 there are now % scheduled jobs, not 3 — re-read '
                    '§3 and confirm none of the five can be reached without a '
                    'session', v_n;
    ELSE
      RAISE NOTICE 'OK    §4 still three scheduled jobs, none touching the five';
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'INFO  §4 cron.job not readable from here; §3 unverified';
  END;
END;
$verify$;
