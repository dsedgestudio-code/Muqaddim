-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99x · THE WALL ANSWERS BECOME THE WHOLE CONVERSATION
--
-- The owner's call, and it replaces a much larger plan.
--
-- ── WHAT THIS IS INSTEAD OF ───────────────────────────────────────────────
-- The alternative was free-text replies: a thread per post, a notification per
-- reply, a moderation story for what people write about each other, and a
-- screen to read it all in. That is a messaging product bolted onto a
-- noticeboard, and every part of it needs maintaining forever.
--
-- A fixed set of answers does the job the organisation actually needs:
--   * nothing to moderate — nobody can write anything
--   * nothing to notify — the In-Charge reads a list, not a stream
--   * every answer AGGREGATES, so twelve people become one number
--   * no free text means no privacy question about what was said
--
-- ── WHY THESE FIVE ────────────────────────────────────────────────────────
-- Each one has to change what the In-Charge DOES, or it is decoration:
--
--   yes      → count them in
--   late     → start without them, keep a place
--   maybe    → nudge closer to the day
--   no       → follow up afterwards
--   call_me  → pick up the phone. This is the one a yes/no/maybe set cannot
--              express, and it is the reason the set was widened: "I cannot
--              come and there is a reason you should hear" is a different act
--              from "no", and the difference is a person the In-Charge would
--              otherwise never ring.
--
-- `yes`, `no` and `maybe` keep their spelling from 99u, so every answer already
-- given survives untouched and no data migration is needed.
--
-- Run AFTER 99w_approve_join_request.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §4.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Widen the answer set ───────────────────────────────────────────────
--
-- A CHECK rather than an enum, still: the next answer this organisation turns
-- out to need is another ALTER rather than a type migration and a rewrite of
-- every dependent view. That decision from 99u is what makes today cheap.

ALTER TABLE wall_post_responses
  DROP CONSTRAINT IF EXISTS wall_post_responses_response_check;

ALTER TABLE wall_post_responses
  ADD CONSTRAINT wall_post_responses_response_check
  CHECK (response IN ('yes', 'late', 'maybe', 'no', 'call_me'));


-- ── §2. The counts the In-Charge reads ─────────────────────────────────────
--
-- Replaces 99u §4. `expected` is the planning number — the people who said
-- they are coming at all, late included — because an In-Charge laying out a
-- room cares that someone is coming, not when they arrive.
--
-- `call_me_count` is deliberately its own column rather than folded into a
-- total. It is not a headcount, it is a TASK LIST, and burying it in a sum
-- would lose the only answer that asks something of the reader.
--
-- security_invoker = true so the caller's RLS narrows it. Without that this
-- reports every wall's answers to anybody who selects from it.
DROP VIEW IF EXISTS wall_rsvp_counts;
CREATE VIEW wall_rsvp_counts WITH (security_invoker = true) AS
SELECT r.post_id,
       COUNT(*) FILTER (WHERE r.response = 'yes')     AS yes_count,
       COUNT(*) FILTER (WHERE r.response = 'late')    AS late_count,
       COUNT(*) FILTER (WHERE r.response = 'maybe')   AS maybe_count,
       COUNT(*) FILTER (WHERE r.response = 'no')      AS no_count,
       COUNT(*) FILTER (WHERE r.response = 'call_me') AS call_me_count,
       COUNT(*) FILTER (WHERE r.response IN ('yes', 'late')) AS expected_count,
       COUNT(*)                                       AS total_count
FROM wall_post_responses r
GROUP BY r.post_id;

GRANT SELECT ON wall_rsvp_counts TO authenticated;


-- ── §3. Who asked to be called ─────────────────────────────────────────────
--
-- The one answer that is a job rather than a number, surfaced as a list with
-- the phone number already on it. Without this the In-Charge would have to
-- open each post, read the answers and look each person up — which is exactly
-- how a feature ends up unused.
--
-- ⚠️ THE PHONE NUMBER IS THE POINT, and it is also why this is a view rather
-- than a client-side join: `profiles_select_own` limits an ordinary member to
-- their OWN row, so a member selecting this sees only themselves, while the
-- In-Charge — who has `profiles_select_circle_ic` over their circle — sees the
-- people they are responsible for. The RLS does the scoping; no filter here
-- could be as correct.
DROP VIEW IF EXISTS wall_callback_requests;
CREATE VIEW wall_callback_requests WITH (security_invoker = true) AS
SELECT r.post_id,
       w.content       AS post_content,
       w.wall_type,
       w.circle_id,
       w.pocket_id,
       w.program_id,
       r.user_id,
       p.full_name,
       p.phone,
       r.created_at,
       r.updated_at
FROM wall_post_responses r
JOIN wall_posts w ON w.id = r.post_id
JOIN profiles   p ON p.id = r.user_id
WHERE r.response = 'call_me';

GRANT SELECT ON wall_callback_requests TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- THE ONE THIS FILE EXISTS FOR. All five answers must be accepted; if the old
-- three-value constraint survived, tapping "Please call me" raises 23514 and
-- the member is told their answer could not be saved.
SELECT 'all five answers allowed' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%call_me%'
             AND pg_get_constraintdef(oid) LIKE '%late%'
            THEN 'OK'
            ELSE 'FAIL — the widened answers will be rejected' END AS status
FROM pg_constraint
WHERE conrelid = 'wall_post_responses'::regclass
  AND conname = 'wall_post_responses_response_check';

-- Nothing already answered may have been invalidated. A row failing the new
-- constraint would have blocked the ALTER, so this is belt to that braces.
SELECT 'existing answers still valid' AS check,
       COUNT(*) AS invalid,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM wall_post_responses
WHERE response NOT IN ('yes', 'late', 'maybe', 'no', 'call_me');

SELECT 'counts view has all five' AS check, COUNT(*) AS columns,
       CASE WHEN COUNT(*) = 5 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'wall_rsvp_counts'
  AND column_name IN ('yes_count', 'late_count', 'maybe_count',
                      'no_count', 'call_me_count');

-- Both views leak every wall in the organisation without this.
SELECT 'both views are security_invoker' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK'
            ELSE 'FAIL — answers leak across walls' END AS status
FROM pg_class
WHERE relname IN ('wall_rsvp_counts', 'wall_callback_requests')
  AND 'security_invoker=true' = ANY(reloptions);

-- Informational: what people have actually said so far.
SELECT 'answers given' AS check,
       response,
       COUNT(*) AS people,
       'INFO' AS status
FROM wall_post_responses
GROUP BY response ORDER BY 3 DESC;
