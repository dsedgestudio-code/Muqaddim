-- 185 — THE REPORTED PROBLEMS GET AN ANSWER.
--
-- ── WHY THIS IS A NUMBERED FILE AND NOT A HAND EDIT ────────────────────────
--
-- It is data, not schema, so it does not have to be here. It is here because
-- CLAUDE.md rule 3 says the backend changes through numbered files and never
-- by hand, and because real members are going to read these words in the app.
-- Text that real members read deserves the same review as a policy does.
--
-- ── WHO WROTE THEM ─────────────────────────────────────────────────────────
--
-- ⚠️ THESE APPEAR AS THE NAZIM'S REPLY. `nazim_note` is rendered next to the
-- report as the organisation's answer, so the wording was drafted, shown to
-- the owner and approved by him before this file was written. Nothing here is
-- a machine talking to a member in the Nazim's name without his say-so.
--
-- Roman Urdu, on the owner's instruction: most of the reports were filed
-- in Roman Urdu or Urdu, and an English reply to an Urdu question is a reply
-- half the audience has to translate.
--
-- ── MATCHED ON THE MESSAGE, AND DELIBERATELY ───────────────────────────────
--
-- ⚠️ NOT ON `id`. The ids are UUIDs generated on the day; pasting them all
-- into a file makes it unreadable and unreviewable, and a mistyped digit
-- silently updates nothing. The message text is what a human reviewing this
-- patch can actually check against the screen.
--
-- Every statement is idempotent: re-running replaces the same note on the same
-- row. `updated_at` is set explicitly because nothing on this table sets it.
--
-- ── STATUS, AND WHAT EACH ONE MEANS ────────────────────────────────────────
--
--   resolved — a real defect, found and fixed in this codebase.
--   seen     — read and answered, but the answer is a question back, or an
--              explanation rather than a change.
--
-- Only two are `resolved`, and both are fixes that exist in git. Marking an
-- answered question as resolved would tell the reporter the matter is closed
-- when it is waiting on them.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 FIXED — the Qibla
--
-- It was waiting on a GPS fix that never arrives indoors, so the screen span
-- forever. It now takes its bearing from the organisation's location. See the
-- commit "The Qibla was waiting for a satellite it was never going to get".
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'resolved',
  updated_at = NOW(),
  nazim_note =
    'Theek kar diya gaya hai. Masla yeh tha ke Qibla GPS signal ka intezaar '
    'karta reh jata tha, aur ghar ke andar woh signal aksar milta hi nahi — '
    'is liye screen sirf chalti rehti thi aur kuch dikhata nahi tha. Ab woh '
    'jamaat ki location se seedha direction nikaal leta hai, GPS ka intezaar '
    'nahi karta. Agli update mein aa jayega. Report karne ka shukriya.'
WHERE message LIKE '%قبلہ%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 FIXED — the Save button on Log a program
--
-- The button sat below the keyboard with no scroll view. Both the circle and
-- pocket forms now scroll.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'resolved',
  updated_at = NOW(),
  nazim_note =
    'Theek kar diya gaya hai. Save ka button keyboard ke neeche chala jata '
    'tha aur us tak scroll karne ka koi rasta nahi tha, is liye lagta tha ke '
    'button hai hi nahi. Ab poora form scroll hota hai. Agli update mein aa '
    'jayega. Report karne ka shukriya.'
WHERE message ILIKE '%save ka option%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 ANSWERED — the daily hadith, and the ayah that does not exist
--
-- The hadith card is on the member dashboard and not on the In-Charge one.
-- The owner's ruling, 2026-09-12: leave it there — an In-Charge dashboard is a
-- working surface. A daily ayah has never been built.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Daily hadith member dashboard par hoti hai. Incharge dashboard par nahi '
    'hoti — woh kaam wali screen hai, is liye wahan nahi rakhi gayi. Jab aap '
    'incharge bane to isi wajah se woh nazar aana band ho gayi. Daily ayah '
    'abhi banai hi nahi gayi, us par baad mein kaam hoga.'
WHERE message ILIKE '%ayah%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 ASKED BACK — prayer times
--
-- The organisation's location and timezone are correct in `org_settings`
-- (Karachi, 24.8607 / 67.0011, Asia/Karachi) and match the compiled fallback,
-- so there is nothing to fix without knowing what he actually saw.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Jamaat ki location aur timezone dono theek set hain (Karachi). Zara yeh '
    'bata dein ke aap ko kya nazar aaya — namaz ke auqaat ghalat aa rahe the, '
    'ya bilkul nahi aa rahe the? Us ke baad hi theek se dekh sakenge.'
WHERE message ILIKE 'prayer time%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 ASKED BACK — the back button in More
--
-- More is a bottom-nav tab for all seven roles, so it has no back button by
-- design. Every screen reachable from it was checked and each one draws its
-- own header with a back button, so the complaint cannot be reproduced from
-- the code without knowing which tile he opened.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'More khud aik tab hai, is liye us mein back button nahi hota — aap '
    'seedha neeche se doosre tab par ja sakte hain. Lekin agar More ke andar '
    'se koi screen khol kar aap wahan phans gaye the, to bata dein kaun si '
    'screen thi. Hum ne sab check ki hain aur sab mein back button hai, is '
    'liye aap ka batana zaroori hai.'
WHERE message ILIKE '%back button%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §6 CONFIRMED, AND NOT YET FIXED — the missing CRUD
--
-- ⚠️ BOTH HALVES OF THIS REPORT ARE TRUE, and checked in the code rather than
-- taken on trust:
--
--   · `updateProgram` and `deleteProgram` exist in `programs_provider.dart`
--     and are called by NOTHING. Only `setGuestCount` is wired. So a logged
--     programme cannot be edited or deleted from anywhere in the app. This is
--     the defect PRODUCT.md names as the project's most common — built at both
--     ends and connected at neither.
--   · `bazms_provider.dart` offers `add` and nothing else. No rename, no
--     delete, no deactivate. A Bazm added by mistake is permanent.
--
-- `seen`, not `resolved`: nothing has been fixed yet, and telling somebody
-- their report is resolved when the button still is not there is worse than
-- saying nothing.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Aap bilkul theek keh rahe hain, aur dono baatein check kar li gayi hain. '
    'Program edit aur delete ka code app ke andar maujood hai lekin kisi '
    'screen se juda hua nahi, is liye button kahin nazar nahi aata. Bazm ko '
    'delete ya band karne ka rasta abhi banaya hi nahi gaya. Dono cheezein '
    'asli kami hain, list mein daal di gayi hain, aur in par kaam hoga. '
    'Tafseel se batane ka shukriya — isi se pata chala ke kahan dekhna hai.'
WHERE message ILIKE '%crud%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §7 ANSWERED — how a fresh instance gets its first office-holder
--
-- A fair question with no deadlock in it, and worth writing down:
--
--   · The first Nazim of a halqa is seated by the Nazim-e-Ilaqa, through
--     "Add Nazim" on the Ilaqa dashboard — `add_nazim()`, which creates the
--     login on a throwaway client so the Ilaqa head does not lose his own
--     session, then seats him.
--   · Every In-Charge after that — circle, bazm, pocket, finance, library —
--     is appointed by the Nazim through `assign_role()`.
--
-- So "there is no In-Charge" is never a stuck state: the Nazim exists first and
-- he is the one who appoints. The only genuine bootstrap is the VERY first
-- Nazim on a brand-new database, who is promoted directly through
-- `promote_user_to_nazim()` — granted to `postgres` and `service_role` only,
-- deliberately, because nothing in an installed app should be able to make
-- somebody a Nazim.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Achha sawal hai. Naye setup mein pehla Nazim, Nazim-e-Ilaqa banata hai — '
    'Ilaqa dashboard mein Add Nazim se. Us ke baad har incharge, chahe circle '
    'ho, bazm, pocket, finance ya library, Nazim khud muqarrar karta hai. Is '
    'liye aisi surat kabhi nahi aati ke koi incharge hi na ho: Nazim pehle se '
    'hota hai aur wohi pehla incharge banata hai. Sirf sab se pehla Nazim, '
    'bilkul naye database par, seedha database se lagaya jata hai — app ke '
    'andar se koi bhi kisi ko Nazim nahi bana sakta, aur yeh jaan boojh kar '
    'aisa rakha gaya hai.'
WHERE message ILIKE '%new instant%' OR message ILIKE '%new instance%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §8 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_total   BIGINT;
  n_noted   BIGINT;
  n_fixed   BIGINT;
  n_open    BIGINT;
  r         RECORD;
BEGIN
  SELECT count(*) INTO n_total FROM problem_reports;
  SELECT count(*) INTO n_noted FROM problem_reports
   WHERE nazim_note IS NOT NULL AND length(btrim(nazim_note)) > 0;
  RAISE NOTICE '%  §1-7 reports carrying an answer: % of %',
    CASE WHEN n_noted = n_total THEN 'OK  ' ELSE 'FAIL' END, n_noted, n_total;

  SELECT count(*) INTO n_fixed FROM problem_reports WHERE status = 'resolved';
  RAISE NOTICE '%  §1-2 marked resolved (the two real defects): %',
    CASE WHEN n_fixed = 2 THEN 'OK  ' ELSE 'FAIL' END, n_fixed;

  -- ⚠️ NOTHING LEFT AT 'open'. A report nobody has looked at reads as ignored,
  -- which is how people stop filing them.
  SELECT count(*) INTO n_open FROM problem_reports WHERE status = 'open';
  RAISE NOTICE '%  §8 reports still unread: %',
    CASE WHEN n_open = 0 THEN 'OK  ' ELSE 'FAIL' END, n_open;

  FOR r IN SELECT status, left(message, 38) AS m FROM problem_reports
            ORDER BY created_at
  LOOP
    RAISE NOTICE 'INFO  [%] %', rpad(r.status, 8), r.m;
  END LOOP;
END
$v$;

COMMIT;
