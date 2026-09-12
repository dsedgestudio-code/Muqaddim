-- 191 — THE REPORTS THAT ARE NOW FIXED, AND THE ONES THAT ARE NOT.
--
-- Patch 185 answered every report open at the time. Since then four of them
-- have actually been fixed, and leaving those at `seen` with a note promising
-- "kaam hoga" — work will be done — is now a lie sitting in front of the
-- person who reported it.
--
-- ── ⚠️ LANGUAGE FOLLOWS THE REPORTER, NOT THE FILE ─────────────────────────
-- 185 was written entirely in Roman Urdu, on the owner's instruction, because
-- most of the reports then were in Roman Urdu or Urdu. The two people filing
-- since write in English. Answering somebody in the language they wrote in is
-- what that instruction was for, so یوشع's reply is Roman Urdu and Farooq's
-- and Umer's are English.
--
-- `resolved` means the fix exists in git and ships in the next build. Anything
-- still waiting on a person — a file, an answer, a decision — stays `seen`,
-- because telling somebody their report is closed while the button is still
-- missing is worse than saying nothing.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 FIXED — the missing CRUD
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'resolved',
  updated_at = NOW(),
  nazim_note =
    'Fixed, both halves. A logged programme can now be edited or deleted — a '
    'pencil and a red cross sit under each one in the programmes list, and '
    'the delete says how many attendance marks go with it before you commit, '
    'because those are what streaks are built from. A Bazm added by mistake '
    'can be deleted by the Nazim: swipe its card. A Bazm that still runs '
    'pockets, or has programmes, expenses or reports against it, is refused '
    'and tells you exactly which thing is in the way. Both are in the next '
    'update. Thank you for the detail — it is what made these findable.'
WHERE message ILIKE '%crud%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 FIXED — the prayer modes
--
-- They were never missing. The sheet has held all three since it was written;
-- it opens on a LONG-PRESS and nothing said so.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'resolved',
  updated_at = NOW(),
  nazim_note =
    'Theek kar diya gaya hai. Option ghayab nahi thay — namaz ke chip ko '
    'THODI DER DABA KAR RAKHEN, to teen option khulte hain: ba-jamaat, '
    'akela, aur qaza. Masla yeh tha ke yeh baat kahin likhi hi nahi thi, is '
    'liye pata hi nahi chalta tha. Ab card ke neeche saaf likha hua hai. '
    'Agli update mein aa jayega. Batane ka shukriya.'
WHERE message ILIKE '%infiradi%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 FIXED — the missing confirmations
--
-- The owner named the screen himself and he was right: `_RankPicker` on the
-- member detail page wrote on the touch that selected a chip.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'resolved',
  updated_at = NOW(),
  nazim_note =
    'Fixed, and you pointed at the right screen. On the member detail page '
    'the rank chips wrote the moment a finger touched one — no question, no '
    'undo — and that rank is what the monthly Rudad counts by, so a stray tap '
    'changed a figure that gets filed upward. It now asks, naming the old '
    'rank and the new one. Two more places were doing the same thing and now '
    'ask as well: accepting or rejecting somebody from the circle dashboard, '
    'which was two small buttons a finger apart with neither asking, and '
    'retiring a collector. Every confirmation in the app is now the iPhone '
    'style you asked for.'
WHERE message ILIKE '%comfrimation%' OR message ILIKE '%confirmation%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 FIXED — the Nazim's view of prayer records
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'resolved',
  updated_at = NOW(),
  nazim_note =
    'Fixed. More → Namaz. Every circle, quietest first, and tapping somebody '
    'opens their full month. The permission was always yours — the database '
    'has admitted the Nazim to these records since they were built — there '
    'was simply no screen anywhere that opened them. That is on us, not on '
    'you for not finding it.'
WHERE message ILIKE '%namaz record%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 HALF FIXED — the shield, and the logo
--
-- The size was a real defect and is corrected. A new logo is a file only the
-- owner can supply, so this stays `seen`.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'The shield is fixed. It was rendering at about half the height of your '
    'name beside it — it measured itself against the wrong piece of text — '
    'and it is now proportionate to the name. That is in the next update. '
    'The logo itself is a different thing: changing it needs a new image '
    'file. Send the artwork and it goes straight in.'
WHERE message ILIKE '%lolg%' OR message ILIKE '%change the logo%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §6 ANSWERED — marking prayers early, and the adhan
--
-- ⚠️ THE ADHAN IS ALMOST CERTAINLY A SWITCH, NOT A FAULT. Every per-prayer
-- reminder defaults to OFF (`_box.get(k, defaultValue: false)`), and nothing
-- is scheduled for a prayer whose switch is off. Push notifications are a
-- different pipe entirely — Firebase — which is exactly why those still
-- arrive while this one does not. Worth asking before digging further.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Two separate things, and thank you for both. On the adhan: the reminders '
    'are OFF for every prayer until you switch them on. Open Prayer times — '
    'it shows "0 of 5 on" at the top when none are. Turn on the ones you '
    'want and it should ring. If they are already on and it still does not, '
    'tell us and we will dig properly, because then it is a real fault. The '
    'other notifications come from a different system, which is why those '
    'keep working. On marking prayers you have not prayed: you are right, and '
    'locking each prayer until its time has come is the plan — it is being '
    'designed now.'
WHERE message ILIKE '%adhan%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §7 ANSWERED — the Islamic date screen
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Agreed — it does not match the rest of the app and it looks like it was '
    'built at a different time, because it was. It is on the list to be '
    'redone properly rather than patched.'
WHERE message ILIKE '%islamic date%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §8 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_total BIGINT; n_noted BIGINT; n_open BIGINT; n_fixed BIGINT; r RECORD;
BEGIN
  SELECT count(*) INTO n_total FROM problem_reports;
  SELECT count(*) INTO n_noted FROM problem_reports
   WHERE nazim_note IS NOT NULL AND length(btrim(nazim_note)) > 0;
  RAISE NOTICE '%  every report carries an answer: % of %',
    CASE WHEN n_noted = n_total THEN 'OK  ' ELSE 'FAIL' END, n_noted, n_total;

  SELECT count(*) INTO n_open FROM problem_reports WHERE status = 'open';
  RAISE NOTICE '%  none left unread: %',
    CASE WHEN n_open = 0 THEN 'OK  ' ELSE 'FAIL' END, n_open;

  -- Seven, and the count is worth stating rather than eyeballing: Qibla, the
  -- Save button, the CRUD, the prayer modes, the confirmations, the Nazim's
  -- Namaz screen — and the bootstrap question, which 185 answered and the
  -- Waiting screen has since made genuinely true rather than merely explained.
  --
  -- ⚠️ THE FIRST DRAFT EXPECTED SIX AND THE CHECK FAILED. It was the
  -- expectation that was wrong, not the data — which is the whole reason to
  -- assert a number instead of reading the list and nodding.
  SELECT count(*) INTO n_fixed FROM problem_reports WHERE status = 'resolved';
  RAISE NOTICE '%  reports marked resolved: % (expected 7)',
    CASE WHEN n_fixed = 7 THEN 'OK  ' ELSE 'FAIL' END, n_fixed;

  -- ⚠️ AND NOTHING IS RESOLVED THAT IS STILL WAITING ON SOMEBODY. The logo
  -- needs artwork, the adhan needs him to check a switch, the date screen
  -- needs designing, and two older ones are questions back to the reporter.
  FOR r IN SELECT status, left(message, 44) AS m FROM problem_reports
            ORDER BY created_at
  LOOP
    RAISE NOTICE 'INFO  [%] %', rpad(r.status, 8), r.m;
  END LOOP;
END
$v$;

COMMIT;
