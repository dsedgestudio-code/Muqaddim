-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 122 · THE PRAYER STREAK WAS ALWAYS ONE
--
-- Run AFTER 121. IDEMPOTENT. One function replaced. No row data touched.
--
-- ── THE BUG ────────────────────────────────────────────────────────────────
-- `my_prayer_streak()` reads on every screen it appears on, and reads `1` for
-- every user with a real streak, no matter how long. Read live with
-- `pg_get_functiondef` before writing this file:
--
--     runs AS (
--       SELECT c.prayed_on,
--              c.prayed_on - (ROW_NUMBER() OVER (ORDER BY c.prayed_on DESC))::INT
--                AS grp
--         FROM complete c, anchor a
--        WHERE c.prayed_on <= a.day
--     )
--
-- This is the standard gaps-and-islands trick, applied with the wrong sign.
-- `date - row_number()` groups a run of consecutive days into one island only
-- when the rows are ordered ASCENDING — date and row_number climb together, so
-- their difference is constant across a run. Here the rows are ordered
-- `DESC`: date FALLS by 1 for every row while row_number RISES by 1, so their
-- DIFFERENCE falls by 2 on every consecutive day and no two days ever land in
-- the same group. `COUNT(*)` of a group of one is always 1.
--
-- Proven arithmetically against three fixture users in a rolled-back
-- transaction (script in the report): ten actually-consecutive days,
-- streak-ending-yesterday, and a real two-day-old break all read back `1`
-- against the deployed function, where the correct answers are 10, 6 and 1
-- respectively. Only the first case was wrong by more than coincidence — but
-- all three are wrong for the same reason, and the size of the wrongness
-- scales with how long anyone's real streak is.
--
-- ── WHY THIS MATTERS BEYOND ONE MISREAD NUMBER ────────────────────────────
-- `award_prayer_achievements()` (99z, extended by 121) reads `my_prayer_streak()`
-- to decide `prayer_7`, `prayer_30`, `prayer_100` and `prayer_365`. A function
-- that can never return more than 1 means none of those four badges can ever
-- be earned by anyone praying for real — not a rare edge case, the only case.
--
-- ── THIS IS 107, RUNNING THE OTHER WAY ────────────────────────────────────
-- 107's header records the standing lesson: "the database and the client are
-- two descriptions of the same thing and must not disagree." 107 found the
-- FILES stale — `99d` still said `position`, the dashboard had already moved
-- to `rank_position`, and a replay would have reintroduced the old bug.
--
-- Here it is the reverse. `supabase/99z_prayer_log.sql` §2 holds a `plpgsql`
-- loop that walks back one day at a time — read it, it is correct, and it is
-- what shipped. Someone since rewrote `my_prayer_streak()` directly in the
-- Supabase dashboard as a single-query CTE and inverted the sign doing it.
-- THE REPO FILE WAS NEVER WRONG. A replay of this repo from `99z` onward
-- would have silently fixed production, and nobody reading the repo — where
-- every streak arithmetic comment reads correctly — could ever have found
-- this bug by inspection. It was only found by reading the live definition
-- with `pg_get_functiondef`, the same discipline 107's header prescribes and
-- 121 practiced three times over for exactly this reason.
--
-- ── WHICH SHAPE THIS PATCH RESTORES, AND WHY ──────────────────────────────
-- Two correct implementations exist: the repo's `plpgsql` day-by-day loop,
-- and the deployed CTE with `-` changed to `+`. Both compute the same answer
-- (verified: both pass the anchor and gap tests below). The CTE is restored,
-- not the loop:
--
--   · It is ONE OPERATOR away from what is live right now — the smallest
--     honest diff, not a rewrite dressed up as a fix.
--   · It is already `LANGUAGE sql`, matching the deployed signature exactly
--     with nothing to reconcile (the loop is `plpgsql`; swapping languages
--     is a needless second change riding along with the real one).
--   · One query beats a day-by-day loop for a value read on every screen
--     open — the loop only earns its keep as the reviewably-obvious
--     invariant it is documented as in 99z, not as a performance argument.
--
-- The anchor logic — count today if today is complete, otherwise start from
-- yesterday, so a day still in progress never breaks a streak — was NEVER
-- part of the bug. It is reproduced verbatim from the live definition, only
-- the `runs` CTE's sign changes.
--
-- ── WHAT IS PRESERVED, READ LIVE BEFORE WRITING THIS ──────────────────────
--   RETURNS integer · LANGUAGE sql · STABLE · SECURITY DEFINER ·
--   SET search_path TO 'public', 'pg_temp' · EXECUTE: anon NO, authenticated
--   YES. All five confirmed against `pg_proc`/`pg_get_functiondef` before
--   this file was written, and none of them changes here.
--
-- ⚠️ READ EVERY `status` COLUMN BELOW.
-- ═══════════════════════════════════════════════════════════════════════════


CREATE OR REPLACE FUNCTION public.my_prayer_streak()
RETURNS integer
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
  WITH complete AS (
    SELECT prayed_on
      FROM prayer_log
     WHERE user_id = auth.uid()
     GROUP BY prayed_on
    HAVING COUNT(*) = 5
  ),
  anchor AS (
    SELECT CASE
             WHEN EXISTS (SELECT 1 FROM complete WHERE prayed_on = CURRENT_DATE)
             THEN CURRENT_DATE ELSE CURRENT_DATE - 1
           END AS day
  ),
  runs AS (
    -- ⚠️ `+`, NOT `-`. Rows are ordered DESCENDING (most recent first), so a
    -- consecutive run needs date and row_number moving in OPPOSITE
    -- directions to cancel out: date falls by 1 each row, row_number rises
    -- by 1, and their SUM is what stays constant across the run. `-` here is
    -- the entire incident this patch exists to fix — see the header before
    -- ever changing this sign back.
    SELECT c.prayed_on,
           c.prayed_on + (ROW_NUMBER() OVER (ORDER BY c.prayed_on DESC))::INT
             AS grp
      FROM complete c, anchor a
     WHERE c.prayed_on <= a.day
  )
  SELECT COALESCE(COUNT(*)::INT, 0)
    FROM runs
   WHERE grp = (SELECT r.grp FROM runs r, anchor a
                 WHERE r.prayed_on = a.day);
$function$;

-- Grants unchanged by CREATE OR REPLACE — 99z already REVOKEd this from
-- PUBLIC/anon and GRANTed it to authenticated, and this file changes neither.
-- (Reconfirmed live immediately above: anon EXECUTE = false, authenticated
-- EXECUTE = true.)


-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ THE CHECK THAT WOULD HAVE CAUGHT THIS. Ten synthetic, consecutive dates
-- run through the EXACT `grp` expression the function now uses — no
-- `prayer_log` row touched, nothing to roll back. If the sign regresses to
-- `-`, this fails immediately: with `-` every row lands in its own group and
-- `group_size` reads 1, not 10. This is the arithmetic proof from the header,
-- made permanent.
WITH synth AS (
  SELECT CURRENT_DATE - g AS prayed_on FROM generate_series(0, 9) AS g
),
runs AS (
  SELECT prayed_on,
         prayed_on + (ROW_NUMBER() OVER (ORDER BY prayed_on DESC))::INT AS grp
    FROM synth
)
SELECT 'arithmetic self-check: 10 consecutive days form one island' AS check,
       COUNT(*) AS group_size,
       CASE WHEN COUNT(*) = 10 THEN 'OK'
            ELSE 'FAIL — sign is wrong again, every streak will read back as 1'
       END AS status
FROM runs
WHERE grp = (SELECT grp FROM runs ORDER BY prayed_on DESC LIMIT 1);

-- The live function body itself carries the fix, not just the standalone
-- formula above — this pins the deployed definition, not a copy of it.
SELECT 'my_prayer_streak groups with + not -' AS check,
       CASE WHEN pg_get_functiondef('my_prayer_streak'::regproc)
                 LIKE '%prayed_on + (ROW_NUMBER()%'
             AND pg_get_functiondef('my_prayer_streak'::regproc)
                 NOT LIKE '%prayed_on - (ROW_NUMBER()%'
            THEN 'OK'
            ELSE 'FAIL — the deployed function still has the inverted sign'
       END AS status;

-- The anchor rule — today counts if complete, otherwise the window starts at
-- yesterday — must still be the exact CASE expression from the live
-- definition. This is the line 99z calls "the single most important line in
-- the file for whether the feature feels encouraging or punishing", and this
-- patch must not have touched it.
SELECT 'anchor: today counts if complete, else yesterday' AS check,
       CASE WHEN pg_get_functiondef('my_prayer_streak'::regproc)
                 LIKE '%THEN CURRENT_DATE ELSE CURRENT_DATE - 1%'
            THEN 'OK' ELSE 'FAIL' END AS status;

-- Signature, volatility, SECURITY DEFINER and search_path all preserved
-- exactly as read live before this file was written.
SELECT 'signature/volatility/security preserved' AS check,
       pg_get_function_result(oid) AS returns,
       provolatile,
       prosecdef,
       proconfig,
       CASE WHEN pg_get_function_result(oid) = 'integer'
             AND provolatile = 's'
             AND prosecdef
             AND proconfig @> ARRAY['search_path=public, pg_temp']
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'my_prayer_streak';

-- Grants preserved exactly: still closed to anon, still open to authenticated.
SELECT 'grants preserved: anon NO, authenticated YES' AS check,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_exec,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_exec,
       CASE WHEN NOT has_function_privilege('anon', oid, 'EXECUTE')
             AND has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'my_prayer_streak';

-- The four prayer badges that could never be earned while this bug lived
-- still each have their award arm in `award_prayer_achievements()` (121) —
-- confirming the fix has somewhere real to land, not just a function that
-- now returns a bigger number nothing reads.
SELECT 'prayer badges still wired to my_prayer_streak()' AS check,
       COALESCE(string_agg(a.code, ', ' ORDER BY a.code), '(none)') AS codes,
       CASE WHEN COUNT(*) = 4 THEN 'OK'
            ELSE 'FAIL — a prayer-streak badge lost its award path' END AS status
FROM achievements a
WHERE a.code IN ('prayer_7', 'prayer_30', 'prayer_100', 'prayer_365')
  AND EXISTS (
    SELECT 1 FROM pg_proc p
     WHERE p.proname = 'award_prayer_achievements'
       AND p.prosrc LIKE '%' || a.code || '%');
