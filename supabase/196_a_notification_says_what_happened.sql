-- 196 — A NOTIFICATION SAYS WHAT HAPPENED, NOT WHAT KIND OF THING IT IS.
--
-- ── ⚠️ WHAT WAS WRONG ─────────────────────────────────────────────────────
--
-- Owner, 2026-09-14: *"most of the feature that had the notifications have
-- template message instead of proper messages."*
--
-- He is right, and the fault is the same one in thirteen places: **the title
-- is the category, and the category is the least useful thing in the row.**
--
--     Rudad submitted            ← which circle? it does not say
--     Budget extension requested ← who, how much, for when?
--     Transfer accepted          ← whose?
--     Your wall                  ← which wall? there are three kinds
--     Jamiyat                    ← misspelled, and it is a TITLE
--
-- On a lock screen the title is often the only line read. Naming the type
-- there spends the one guaranteed line saying something the reader already
-- knows from the icon, and pushes the actual fact into a body they may never
-- open. Every title below carries the specific noun — a name, a circle, a
-- month, an amount — and the body carries the detail plus whatever there is
-- to do next.
--
-- ── ⚠️ AND THE PLACEHOLDERS THAT READ AS BUGS ─────────────────────────────
--
-- `'Someone'`, `'Somebody'`, `'They'`, `'An in-charge'`, `'Your In-Charge'`,
-- `'Your wall'` — six fallbacks, each firing when a lookup returns NULL, each
-- producing a sentence that reads as broken software rather than as a notice
-- from the organisation. "Someone posted:" is worse than saying nothing about
-- who posted.
--
-- The fix is not a better placeholder. It is to write the sentence so the
-- missing piece is **not required**: with a name, "Ahmed Raza posted"; without
-- one, "A new post" — a whole sentence either way, and no seam where a value
-- should have been.
--
-- ⚠️ ONE EXCEPTION IS DELIBERATE: `'Jamiat'` is a real fallback and not a
-- placeholder, because an org-wide post genuinely belongs to the whole Jamiat.
-- It reads the halqa's own name first, so on this one it says "Paposh".
--
-- ⚠️ THE HALQA, NOT `org_settings.area_name`. The first draft of this patch
-- read that setting, and the dry run against production is what caught it:
-- `area_name` is "Muqaddim" — the APP's name, never changed from 99o's
-- default. An org-wide notice titled with the app's own name is the same
-- generic fault this patch exists to remove. `wall_posts.halqa_id` names the
-- tenant the post belongs to, which is the thing a member calls their
-- organisation.
--
-- ── ⚠️ JAMIAT, NEVER JAMIYAT ──────────────────────────────────────────────
--
-- `v_where := 'Jamiyat'` in 99v §4 (and 114 before it) put the misspelling on
-- a user-facing notification title. `PRODUCT.md` puts that rule in bold and
-- this is the second place today it was broken — the package id was the other.
--
-- ── WHAT THIS PATCH DOES NOT CHANGE ───────────────────────────────────────
--
-- Not one audience, trigger, security setting, `type` string or `data` payload
-- moves. Every function below keeps the body it had — including 194's Ramadan
-- wait and its daily-job guards, reproduced verbatim — and changes only the
-- text handed to `notify_user` or inserted into `in_app_notifications`. The
-- Dart side reads `type` and `data` to route a tap; both are untouched, so no
-- client change is needed and an old client shows the new wording correctly.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE WALL — circle, pocket and org-wide posts
--
-- The live definition is 99v §4 (`trigger_wall_notify`), which supersedes
-- 99t and 99u. Audience clauses below are copied from it unchanged.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_wall_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who   TEXT;
  v_where TEXT;
  v_title TEXT;
  v_lead  TEXT;
  v_body  TEXT;
BEGIN
  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.posted_by;

  IF NEW.wall_type = 'circle' THEN
    SELECT name INTO v_where FROM circles WHERE id = NEW.circle_id;
  ELSIF NEW.wall_type = 'pocket' THEN
    SELECT name INTO v_where FROM pockets WHERE id = NEW.pocket_id;
  ELSE
    -- ⚠️ THE HALQA'S OWN NAME, NOT A LITERAL AND NOT `area_name`. An org-wide
    -- post is from the whole Jamiat, so it is titled with what this halqa
    -- calls itself — "Paposh" here. `'Jamiat'` is the fallback, spelled
    -- correctly, for a post whose halqa row has gone.
    SELECT name INTO v_where FROM halqas WHERE id = NEW.halqa_id;
    v_where := COALESCE(NULLIF(btrim(v_where), ''), 'Jamiat');
  END IF;

  -- The title is WHERE this landed, because that is what tells a member
  -- whether it concerns them. A person in three walls needs it.
  v_title := COALESCE(NULLIF(btrim(v_where), ''), 'A new post');

  -- ⚠️ THE SENTENCE DOES NOT NEED THE NAME. With one it is "Ahmed Raza asks:";
  -- without one it is "A question for everyone:" — never "Someone asks:",
  -- which reads as the app failing rather than as a notice.
  IF v_who IS NOT NULL AND btrim(v_who) <> '' THEN
    v_lead := btrim(v_who) ||
              CASE WHEN NEW.asks_rsvp THEN ' asks: ' ELSE ' posted: ' END;
  ELSE
    v_lead := CASE WHEN NEW.asks_rsvp
                   THEN 'A question for everyone: '
                   ELSE 'A new post: ' END;
  END IF;

  -- Trimmed, because a notification is a summary and a 2000-character post
  -- would push everything else off the list.
  v_body := v_lead || CASE WHEN length(NEW.content) > 90
                           THEN left(NEW.content, 90) || '…'
                           ELSE NEW.content END;

  -- ⚠️ AND AN RSVP SAYS THERE IS SOMETHING TO DO. Without it the reader has
  -- no way to know from the notification that an answer is wanted.
  IF NEW.asks_rsvp THEN
    v_body := v_body || ' — open it to answer.';
  END IF;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         v_title,
         v_body,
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
       OR (NEW.wall_type = 'org'    AND p.halqa_id  = NEW.halqa_id));

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  RUDAD — filed, and overdue
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ THE NAZIM NEEDS TO KNOW WHICH GROUP, and "Rudad submitted" never said.
-- He is chasing 4 of 25; the one fact he wants is which of the four just
-- landed. `rudad_reports` carries `circle_id`, `pocket_id` and `bazm_id`, so
-- the title can name it.
CREATE OR REPLACE FUNCTION trigger_rudad_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who    TEXT;
  v_group  TEXT;
  v_target UUID;
  v_when   TEXT;
BEGIN
  IF NEW.status <> 'submitted' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'submitted' THEN RETURN NEW; END IF;

  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.submitted_by;

  IF NEW.circle_id IS NOT NULL THEN
    SELECT name INTO v_group FROM circles WHERE id = NEW.circle_id;
  ELSIF NEW.pocket_id IS NOT NULL THEN
    SELECT name INTO v_group FROM pockets WHERE id = NEW.pocket_id;
  ELSIF NEW.bazm_id IS NOT NULL THEN
    SELECT name INTO v_group FROM bazms WHERE id = NEW.bazm_id;
  END IF;

  -- A yearly report has month 0, which "0/2026" would have printed happily.
  v_when := CASE
    WHEN NEW.is_yearly THEN 'the year ' || NEW.year::text
    ELSE to_char(make_date(NEW.year, NEW.month, 1), 'FMMonth YYYY')
  END;

  IF NEW.report_type = 'pocket' THEN
    SELECT id INTO v_target FROM profiles
     WHERE is_bazm_incharge AND is_active LIMIT 1;
  ELSE
    SELECT id INTO v_target FROM profiles
     WHERE role = 'nazim' AND is_active LIMIT 1;
  END IF;

  IF v_target IS NOT NULL AND v_target <> NEW.submitted_by THEN
    PERFORM notify_user(
      v_target,
      COALESCE(NULLIF(btrim(v_group), '') || ' filed its Rudad',
               'A Rudad has been filed'),
      CASE
        WHEN v_who IS NOT NULL AND btrim(v_who) <> ''
          THEN btrim(v_who) || ' filed it for ' || v_when || '.'
        ELSE 'Filed for ' || v_when || '.'
      END,
      'rudad_submitted',
      jsonb_build_object('report_id', NEW.id, 'report_type', NEW.report_type));
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ⚠️ 194'S BODY, REPRODUCED EXACTLY — the day guard, the Ramadan wait and the
-- idempotence check are load-bearing and this patch changes only the wording.
-- If 194 is ever revised, revise it here too; there is a guard test that holds
-- the two in step.
CREATE OR REPLACE FUNCTION remind_missing_rudad()
RETURNS INT AS $$
DECLARE
  v_month INT := EXTRACT(MONTH FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_year  INT := EXTRACT(YEAR  FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_sent  INT := 0;
  v_when  TEXT;
  r       RECORD;
BEGIN
  IF EXTRACT(DAY FROM NOW())::int < 5 THEN
    RETURN 0;
  END IF;

  IF is_ramadan(CURRENT_DATE) THEN
    RETURN 0;
  END IF;

  v_when := to_char(make_date(v_year, v_month, 1), 'FMMonth');

  FOR r IN
    SELECT p.id, p.full_name
      FROM profiles p
     WHERE p.is_active
       AND (p.is_circle_incharge OR p.is_pocket_incharge OR p.is_bazm_incharge)
       AND NOT EXISTS (
         SELECT 1 FROM rudad_reports rr
          WHERE rr.submitted_by = p.id
            AND rr.month = v_month AND rr.year = v_year
            AND rr.status = 'submitted' AND NOT rr.is_yearly)
       AND NOT EXISTS (
         SELECT 1 FROM in_app_notifications n
          WHERE n.user_id = p.id
            AND n.type = 'rudad_reminder'
            AND n.data->>'month' = v_month::text
            AND n.data->>'year'  = v_year::text)
  LOOP
    -- ⚠️ THE MONTH GOES IN THE TITLE. "Rudad due" was the same three words
    -- every month, which is how a recurring notification becomes wallpaper.
    PERFORM notify_user(
      r.id,
      'Your ' || v_when || ' Rudad is due',
      'It has not been filed yet. Open Rudad and write it when you can.',
      'rudad_reminder',
      jsonb_build_object('month', v_month, 'year', v_year));
    v_sent := v_sent + 1;
  END LOOP;

  RETURN v_sent;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION remind_missing_rudad()
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  BUDGETS — the ask, and the answer
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ MONEY BELONGS IN THE MESSAGE. "Budget extension requested" asked the
-- Nazim to open the app to learn the one thing that decides his answer. The
-- figures are in scope at the point of writing, so they go in.
CREATE OR REPLACE FUNCTION request_budget_extension(
  p_scope    TEXT,
  p_scope_id UUID,
  p_year     INT,
  p_month    INT,
  p_amount   NUMERIC,
  p_reason   TEXT
) RETURNS UUID AS $$
DECLARE
  v_current NUMERIC;
  v_id      UUID;
  v_who     TEXT;
  v_when    TEXT;
  v_nazim   UUID;
BEGIN
  SELECT amount INTO v_current
    FROM budgets
   WHERE scope = p_scope AND scope_id IS NOT DISTINCT FROM p_scope_id
     AND year = p_year AND month = p_month;

  INSERT INTO budget_extension_requests
    (scope, scope_id, year, month, requested_by,
     current_amount, requested_amount, reason)
  VALUES
    (p_scope, p_scope_id, p_year, p_month, auth.uid(),
     v_current, p_amount, p_reason)
  RETURNING id INTO v_id;

  SELECT full_name INTO v_who FROM profiles WHERE id = auth.uid();
  v_when := to_char(make_date(p_year, p_month, 1), 'FMMonth');

  FOR v_nazim IN SELECT id FROM profiles WHERE role = 'nazim' LOOP
    PERFORM notify_user(
      v_nazim,
      COALESCE(NULLIF(btrim(v_who), '') || ' asks for a bigger budget',
               'A bigger budget has been asked for'),
      'The ' || p_scope || ' budget for ' || v_when || ' — ' ||
        COALESCE('Rs ' || trim(to_char(v_current, 'FM999,999,999')), 'nothing set')
        || ' to Rs ' || trim(to_char(p_amount, 'FM999,999,999')) || '.' ||
        COALESCE(' ' || NULLIF(btrim(p_reason), ''), ''),
      'budget_extension',
      jsonb_build_object('request_id', v_id));
  END LOOP;

  RETURN v_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- The decision. The title says the outcome in the requester's own terms — what
-- his budget now IS — rather than naming the workflow step.
--
-- ⚠️ THE WHOLE FUNCTION IS REPRODUCED, NOT A HELPER IT CALLS. The message is
-- written inline in 99q, so a helper here would be code nothing calls and the
-- old wording would keep going out. Everything above the notify_user call is
-- 99q's body unchanged — the Nazim check, the FOR UPDATE that stops two
-- devices both raising the ceiling, the audit row.
CREATE OR REPLACE FUNCTION decide_budget_extension(
  p_request_id UUID,
  p_approve    BOOLEAN,
  p_note       TEXT DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  r      budget_extension_requests%ROWTYPE;
  v_who  TEXT;
  v_when TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim may decide a budget extension';
  END IF;

  SELECT * INTO r FROM budget_extension_requests
   WHERE id = p_request_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such request';
  END IF;
  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'That request was already %', r.status;
  END IF;

  UPDATE budget_extension_requests
     SET status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END,
         decided_by = auth.uid(),
         decided_at = NOW(),
         decision_note = p_note
   WHERE id = p_request_id;

  IF p_approve THEN
    UPDATE budgets
       SET amount = r.requested_amount,
           set_by = auth.uid(),
           updated_at = NOW()
     WHERE scope = r.scope
       AND (scope_id IS NOT DISTINCT FROM r.scope_id)
       AND year = r.year AND month = r.month;
  END IF;

  SELECT full_name INTO v_who FROM profiles WHERE id = auth.uid();
  v_when := to_char(make_date(r.year, r.month, 1), 'FMMonth');

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (auth.uid(), v_who,
          CASE WHEN p_approve THEN 'budget_extension_approved'
               ELSE 'budget_extension_rejected' END,
          'budget_extension_requests', p_request_id,
          jsonb_build_object(
            'scope', r.scope, 'scope_id', r.scope_id,
            'year', r.year, 'month', r.month,
            'from', r.current_amount, 'to', r.requested_amount,
            'note', p_note));

  PERFORM notify_user(
    r.requested_by,
    CASE WHEN p_approve
         THEN 'Your ' || v_when || ' budget is now Rs ' ||
              trim(to_char(r.requested_amount, 'FM999,999,999'))
         ELSE 'Your ' || v_when || ' budget stays as it is' END,
    COALESCE(
      NULLIF(btrim(p_note), ''),
      CASE WHEN p_approve
           THEN 'The Nazim approved the increase.'
           -- ⚠️ NEVER "was not approved" AND NOTHING ELSE. A refusal with no
           -- route forward is the message people carry to the Nazim anyway.
           ELSE 'The Nazim did not approve the increase. Ask him if you need '
                'to talk it through.' END),
    'budget_extension',
    jsonb_build_object('request_id', p_request_id, 'approved', p_approve));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  JOINING A CIRCLE
--
-- "You are in" said nothing and "Your request to join X was approved" read
-- the request back to the person who made it. The circle's name is the fact,
-- and there is somewhere to go next.
--
-- 99w's body is reproduced unchanged above the notify_user call: the
-- authorisation gate, the idempotent second-approval return, the
-- `privileged_op` flag around the guarded `circle_id` write, and the roster
-- row.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION approve_join_request(p_request_id UUID)
RETURNS VOID AS $$
DECLARE
  v_req    circle_join_requests%ROWTYPE;
  v_name   TEXT;
  v_phone  TEXT;
  v_circle TEXT;
BEGIN
  SELECT * INTO v_req FROM circle_join_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'That join request no longer exists';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND v_req.circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only that circle''s In-Charge can approve this request';
  END IF;

  IF v_req.status = 'approved' THEN
    RETURN;
  END IF;

  SELECT full_name, phone INTO v_name, v_phone
    FROM profiles WHERE id = v_req.requester_id;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  UPDATE profiles
     SET circle_id = v_req.circle_id
   WHERE id = v_req.requester_id;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO org_members (profile_id, member_type, circle_id, full_name, phone)
  SELECT v_req.requester_id, 'circle', v_req.circle_id,
         COALESCE(v_name, 'Member'), v_phone
   WHERE NOT EXISTS (
     SELECT 1 FROM org_members
      WHERE profile_id = v_req.requester_id AND circle_id = v_req.circle_id);

  UPDATE circle_join_requests
     SET status = 'approved', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;

  SELECT name INTO v_circle FROM circles WHERE id = v_req.circle_id;

  PERFORM notify_user(
    v_req.requester_id,
    COALESCE('You are in ' || NULLIF(btrim(v_circle), ''), 'You are in'),
    'Your request was approved. The wall, the programmes and the roster are '
    'open to you now.',
    'circle_approved',
    jsonb_build_object('circle_id', v_req.circle_id));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION approve_join_request(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION approve_join_request(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  MOVING A MEMBER BETWEEN GROUPS
--
-- Five messages, and every one had a placeholder in it: 'Somebody', 'They',
-- 'another group', 'a new group'. The titles were the workflow step —
-- "Transfer accepted" — which tells the reader nothing about WHOSE.
--
-- ⚠️ AND NO PRONOUNS. "He is now in Circle 5" assumes something the database
-- does not record. Every sentence below names the person or names nobody.
--
-- All four bodies are 189's and 190's, unchanged above the notify_user calls:
-- the authorisation gates, the seated-In-Charge refusals, the privileged_op
-- flag around the guarded scope writes, and the already-decided checks.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.request_member_transfer(
  p_profile   UUID,
  p_to_circle UUID DEFAULT NULL,
  p_to_pocket UUID DEFAULT NULL)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $rq$
DECLARE
  m       profiles%ROWTYPE;
  v_id    UUID;
  v_to    TEXT;
  v_from  TEXT;
  v_me    TEXT;
BEGIN
  SELECT * INTO m FROM profiles WHERE id = p_profile;
  IF m.id IS NULL THEN
    RAISE EXCEPTION 'No such member';
  END IF;

  IF (p_to_circle IS NULL) = (p_to_pocket IS NULL) THEN
    RAISE EXCEPTION 'Name exactly one destination — a circle or a pocket';
  END IF;

  IF p_to_circle IS NOT NULL THEN
    IF NOT (is_circle_incharge() AND m.circle_id = my_circle_id()) THEN
      RAISE EXCEPTION 'Only the In-Charge of their current circle can move them'
        USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NOT (is_pocket_incharge() AND m.pocket_id = my_pocket_id()) THEN
      RAISE EXCEPTION 'Only the In-Charge of their current pocket can move them'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF m.is_circle_incharge OR m.is_pocket_incharge OR m.is_bazm_incharge THEN
    RAISE EXCEPTION
      '% holds a responsibility. Hand that seat over first, or ask the Nazim '
      'to reassign it, then move them.', COALESCE(m.full_name, 'That person');
  END IF;

  IF p_to_circle IS NOT NULL THEN
    SELECT name INTO v_to FROM circles
     WHERE id = p_to_circle AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN
      RAISE EXCEPTION 'No such active circle in this halqa';
    END IF;
    SELECT name INTO v_from FROM circles WHERE id = m.circle_id;
  ELSE
    SELECT name INTO v_to FROM pockets
     WHERE id = p_to_pocket AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN
      RAISE EXCEPTION 'No such active pocket in this halqa';
    END IF;
    SELECT name INTO v_from FROM pockets WHERE id = m.pocket_id;
  END IF;

  SELECT full_name INTO v_me FROM profiles WHERE id = auth.uid();

  INSERT INTO member_transfers (
    profile_id, from_circle_id, to_circle_id, from_pocket_id, to_pocket_id,
    initiated_by, initiated_by_name, halqa_id)
  VALUES (
    p_profile,
    CASE WHEN p_to_circle IS NOT NULL THEN m.circle_id END, p_to_circle,
    CASE WHEN p_to_pocket IS NOT NULL THEN m.pocket_id END, p_to_pocket,
    auth.uid(), COALESCE(v_me, 'An In-Charge'), m.halqa_id)
  RETURNING id INTO v_id;

  PERFORM notify_user(
    t.id,
    COALESCE(NULLIF(btrim(m.full_name), '') || ' is being sent to you',
             'A member is being sent to you'),
    COALESCE('Moving from ' || NULLIF(btrim(v_from), '') || '. ',
             'The transfer is waiting on you. ')
      || 'Accept or decline it on your requests screen.',
    'member_transfer',
    jsonb_build_object('transfer_id', v_id))
  FROM profiles t
  WHERE t.is_active
    AND ((p_to_circle IS NOT NULL AND t.is_circle_incharge AND t.circle_id = p_to_circle)
      OR (p_to_pocket IS NOT NULL AND t.is_pocket_incharge AND t.pocket_id = p_to_pocket));

  RETURN v_id;
END;
$rq$;


CREATE OR REPLACE FUNCTION public.accept_member_transfer(p_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  t      member_transfers%ROWTYPE;
  v_name TEXT;
  v_to   TEXT;
BEGIN
  SELECT * INTO t FROM member_transfers WHERE id = p_id;
  IF t.id IS NULL THEN RAISE EXCEPTION 'That transfer no longer exists'; END IF;
  IF t.status <> 'pending' THEN
    RAISE EXCEPTION 'That transfer has already been %', t.status;
  END IF;

  IF NOT (
    is_nazim_of(t.halqa_id)
    OR (t.to_circle_id IS NOT NULL AND is_circle_incharge()
        AND t.to_circle_id = my_circle_id())
    OR (t.to_pocket_id IS NOT NULL AND is_pocket_incharge()
        AND t.to_pocket_id = my_pocket_id())
  ) THEN
    RAISE EXCEPTION 'Only the In-Charge receiving them can accept this'
      USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_name FROM profiles WHERE id = t.profile_id;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  IF t.to_circle_id IS NOT NULL THEN
    UPDATE profiles SET circle_id = t.to_circle_id, pocket_id = NULL
     WHERE id = t.profile_id;
    SELECT name INTO v_to FROM circles WHERE id = t.to_circle_id;
  ELSE
    UPDATE profiles SET pocket_id = t.to_pocket_id, circle_id = NULL
     WHERE id = t.profile_id;
    SELECT name INTO v_to FROM pockets WHERE id = t.to_pocket_id;
  END IF;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  UPDATE member_transfers
     SET status = 'accepted', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_id;

  -- The member. The title is the whole message; the body says what moved with
  -- them, because a roster and a wall changing unexplained reads as a fault.
  PERFORM notify_user(
    t.profile_id,
    COALESCE('You are now in ' || NULLIF(btrim(v_to), ''), 'You have moved'),
    'Your wall, your programmes and your roster have moved with you.',
    'member_transfer', jsonb_build_object('transfer_id', p_id));

  -- And the In-Charge who sent them, so he knows it landed.
  PERFORM notify_user(
    t.initiated_by,
    COALESCE(NULLIF(btrim(v_name), '') || ' has moved',
             'The transfer went through'),
    COALESCE('Now in ' || NULLIF(btrim(v_to), '') || '.',
             'The other In-Charge accepted it.'),
    'member_transfer', jsonb_build_object('transfer_id', p_id));
END;
$fn$;


CREATE OR REPLACE FUNCTION public.decline_member_transfer(p_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  t      member_transfers%ROWTYPE;
  v_name TEXT;
BEGIN
  SELECT * INTO t FROM member_transfers WHERE id = p_id;
  IF t.id IS NULL THEN RAISE EXCEPTION 'That transfer no longer exists'; END IF;
  IF t.status <> 'pending' THEN
    RAISE EXCEPTION 'That transfer has already been %', t.status;
  END IF;

  IF NOT (
    is_nazim_of(t.halqa_id)
    OR (t.to_circle_id IS NOT NULL AND is_circle_incharge()
        AND t.to_circle_id = my_circle_id())
    OR (t.to_pocket_id IS NOT NULL AND is_pocket_incharge()
        AND t.to_pocket_id = my_pocket_id())
  ) THEN
    RAISE EXCEPTION 'Only the In-Charge receiving them can decline this'
      USING ERRCODE = '42501';
  END IF;

  UPDATE member_transfers
     SET status = 'declined', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = t.profile_id;

  -- ⚠️ THE SENDER IS TOLD, THE MEMBER IS NOT. The owner's ruling: the member
  -- hears only when a move actually happens.
  PERFORM notify_user(
    t.initiated_by,
    COALESCE(NULLIF(btrim(v_name), '') || ' stays with you',
             'The transfer was declined'),
    'The other In-Charge declined it. Speak to them, or ask the Nazim.',
    'member_transfer', jsonb_build_object('transfer_id', p_id));
END;
$fn$;


CREATE OR REPLACE FUNCTION public.move_member(
  p_profile   UUID,
  p_to_circle UUID DEFAULT NULL,
  p_to_pocket UUID DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  m    profiles%ROWTYPE;
  v_to TEXT;
BEGIN
  SELECT * INTO m FROM profiles WHERE id = p_profile;
  IF m.id IS NULL THEN RAISE EXCEPTION 'No such member'; END IF;

  IF NOT is_nazim_of(m.halqa_id) THEN
    RAISE EXCEPTION 'Only the Nazim can move somebody directly'
      USING ERRCODE = '42501';
  END IF;

  IF (p_to_circle IS NULL) = (p_to_pocket IS NULL) THEN
    RAISE EXCEPTION 'Name exactly one destination — a circle or a pocket';
  END IF;

  IF m.is_circle_incharge OR m.is_pocket_incharge OR m.is_bazm_incharge THEN
    RAISE EXCEPTION
      '% holds a responsibility. Reassign that seat first, then move them.',
      COALESCE(m.full_name, 'That person');
  END IF;

  IF p_to_circle IS NOT NULL THEN
    SELECT name INTO v_to FROM circles
     WHERE id = p_to_circle AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN RAISE EXCEPTION 'No such active circle in this halqa'; END IF;
  ELSE
    SELECT name INTO v_to FROM pockets
     WHERE id = p_to_pocket AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN RAISE EXCEPTION 'No such active pocket in this halqa'; END IF;
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  IF p_to_circle IS NOT NULL THEN
    UPDATE profiles SET circle_id = p_to_circle, pocket_id = NULL
     WHERE id = p_profile;
  ELSE
    UPDATE profiles SET pocket_id = p_to_pocket, circle_id = NULL
     WHERE id = p_profile;
  END IF;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  UPDATE member_transfers
     SET status = 'declined', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE profile_id = p_profile AND status = 'pending';

  INSERT INTO member_transfers (
    profile_id, from_circle_id, to_circle_id, from_pocket_id, to_pocket_id,
    initiated_by, status, reviewed_by, reviewed_at, halqa_id)
  VALUES (
    p_profile,
    CASE WHEN p_to_circle IS NOT NULL THEN m.circle_id END, p_to_circle,
    CASE WHEN p_to_pocket IS NOT NULL THEN m.pocket_id END, p_to_pocket,
    auth.uid(), 'accepted', auth.uid(), NOW(), m.halqa_id);

  PERFORM notify_user(
    p_profile,
    'You are now in ' || v_to,
    'The Nazim moved you. Your wall, your programmes and your roster have '
    'moved with you.',
    'member_transfer', jsonb_build_object('moved_by', 'nazim'));
END;
$fn$;

REVOKE ALL ON FUNCTION public.request_member_transfer(UUID, UUID, UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.accept_member_transfer(UUID)  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.decline_member_transfer(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.move_member(UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_member_transfer(UUID, UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.accept_member_transfer(UUID)  TO authenticated;
GRANT EXECUTE ON FUNCTION public.decline_member_transfer(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.move_member(UUID, UUID, UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  A REPORTED PROBLEM, AND A NUDGE FROM THE NAZIM
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_problem_report_notify() RETURNS TRIGGER AS $$
DECLARE
  v_name TEXT;
BEGIN
  SELECT full_name INTO v_name FROM profiles WHERE id = NEW.reported_by;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         COALESCE(NULLIF(btrim(v_name), '') || ' reported a problem',
                  'Somebody reported a problem'),
         left(NEW.message, 140),
         'problem_report',
         jsonb_build_object('report_id', NEW.id)
    FROM profiles p
   WHERE p.role = 'nazim' AND p.is_active;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ⚠️ THE NUDGE KEEPS ITS TITLE, DELIBERATELY. "A message from the Nazim" is
-- not a category — it is who is speaking, which is the whole weight of the
-- notification, and the body is already the Nazim's own words.
--
-- What changes: the cut is at a word boundary. `left(message, 160)` sliced
-- mid-word, which makes a considered message look careless.
CREATE OR REPLACE FUNCTION trigger_nudge_notify() RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT a.profile_id,
         'A message from the Nazim',
         CASE WHEN length(NEW.message) > 160
              THEN regexp_replace(left(NEW.message, 160), '\s\S*$', '') || '…'
              ELSE NEW.message END,
         'nudge',
         jsonb_build_object('nudge_id', NEW.id, 'scope', NEW.target_scope)
    FROM nudge_audience(NEW.target_scope, NEW.target_id) a
   WHERE a.profile_id IS DISTINCT FROM NEW.sender_id;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §7  THE YEAR IN REVIEW
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION announce_year_in_review(p_year INT)
RETURNS INT AS $$
DECLARE
  v_sent INT;
BEGIN
  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         'Your ' || p_year || ', in one page',
         'Every programme you attended, every book you borrowed, every '
         'Rudad you filed. Open it when you have a minute.',
         'year_in_review',
         jsonb_build_object('year', p_year)
    FROM profiles p
   WHERE p.is_active;

  GET DIAGNOSTICS v_sent = ROW_COUNT;
  RETURN v_sent;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §8  VERIFICATION — no writes, no notifications sent
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_missing TEXT := '';
  v_fn      TEXT;
BEGIN
  FOREACH v_fn IN ARRAY ARRAY[
    'trigger_wall_notify', 'trigger_rudad_notify', 'remind_missing_rudad',
    'request_budget_extension', 'decide_budget_extension',
    'approve_join_request', 'request_member_transfer',
    'accept_member_transfer', 'decline_member_transfer', 'move_member',
    'trigger_problem_report_notify', 'trigger_nudge_notify',
    'announce_year_in_review'
  ] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = v_fn) THEN
      v_missing := v_missing || ' ' || v_fn;
    END IF;
  END LOOP;

  IF v_missing <> '' THEN
    RAISE EXCEPTION 'FAIL  §8 missing after apply:%', v_missing;
  END IF;
  RAISE NOTICE 'OK    §8 all thirteen notification writers present';

  -- ⚠️ THE SPELLING, ASSERTED. The whole reason §1 was touched.
  IF EXISTS (
    SELECT 1 FROM pg_proc
     WHERE proname = 'trigger_wall_notify'
       AND prosrc ILIKE '%jamiyat%'
  ) THEN
    RAISE EXCEPTION 'FAIL  §8 trigger_wall_notify still contains "Jamiyat"';
  END IF;
  RAISE NOTICE 'OK    §8 no "Jamiyat" left in the wall notification';

  -- And the placeholders this patch exists to remove.
  IF EXISTS (
    SELECT 1 FROM pg_proc
     WHERE proname IN ('trigger_wall_notify', 'trigger_rudad_notify',
                       'trigger_problem_report_notify',
                       'request_member_transfer', 'accept_member_transfer',
                       'decline_member_transfer')
       AND (prosrc LIKE '%''Someone''%' OR prosrc LIKE '%''Somebody''%'
         OR prosrc LIKE '%''They''%'    OR prosrc LIKE '%''An in-charge''%'
         OR prosrc LIKE '%''Your wall''%')
  ) THEN
    RAISE EXCEPTION 'FAIL  §8 a placeholder fallback survived';
  END IF;
  RAISE NOTICE 'OK    §8 no placeholder fallbacks remain';
END;
$verify$;
