-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 110: A BADGE IS CELEBRATED ONCE, PER PERSON, NOT PER DEVICE
-- ═══════════════════════════════════════════════════════════════════════════
--
-- BUILD_18 item 23: the Nazim is shown the same achievement every time he
-- signs in. This is the SECOND attempt at it, and the first one is the reason
-- for this one.
--
-- ⚠️ THE FIRST FIX WAS RIGHT ABOUT THE BUG AND WRONG ABOUT WHERE IT LIVED.
-- `role_shell.dart` kept a "seen" list in a Hive box, first under one
-- device-wide key (so two people sharing a phone each replayed the other's
-- badges), then under one key per user id. The second version reads correctly
-- and still failed on the device, and after re-checking every step — the box
-- IS opened before runApp, the ids ARE the stable `achievements.id` and not
-- per-award row ids, nothing clears the box on sign-out — there was no fourth
-- device-storage theory worth shipping.
--
-- Because the mistake was not in the list. It was in keeping the list ON THE
-- PHONE. "Has this person been shown this badge" is a fact about the person.
-- Held on the device it is destroyed by a reinstall, by clearing app data, by
-- a Hive write that never flushed — and by the ordinary case of someone using
-- a second phone. None of those report anything: the parade simply plays
-- again, which is exactly what the owner keeps seeing.
--
-- Held here, it survives all of that, works across devices, and lets the app
-- DELETE the seen-set, the per-user key and the fresh-device special case
-- rather than carry a fourth version of them.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── §1. The column ─────────────────────────────────────────────────────────

ALTER TABLE member_achievements
  ADD COLUMN IF NOT EXISTS celebrated_at TIMESTAMPTZ;

COMMENT ON COLUMN member_achievements.celebrated_at IS
  'When the overlay for this award was actually shown to the person. NULL '
  'means it is still owed one. Set only through mark_achievements_celebrated().';

-- ── §2. Backfill — every existing award counts as already shown ────────────
--
-- This is the "a fresh device is not a parade" rule from `role_shell.dart`,
-- kept, but applied ONCE and permanently instead of being re-decided on every
-- device from an empty local set.
--
-- Everything earned before this patch is marked celebrated whether or not it
-- ever actually was. That is the right way round: showing eleven overlays in a
-- row to someone who has been using the app for months is worse than quietly
-- skipping a badge they have already seen on their honours screen. From here
-- on, every new award is NULL and gets exactly one celebration.
--
-- `earned_at`, not `NOW()`, so the column reads as history rather than as
-- "everybody was congratulated the day we deployed this".

UPDATE member_achievements
   SET celebrated_at = earned_at
 WHERE celebrated_at IS NULL;

-- ── §3. The only way to set it ─────────────────────────────────────────────
--
-- SECURITY DEFINER because `100` revoked INSERT, UPDATE and DELETE on this
-- table from clients on purpose — badges are awarded by the server or not at
-- all, and that stays true. This function widens exactly one column for
-- exactly one person: the WHERE clause pins `entity_id` to `auth.uid()`, so
-- the argument cannot be used to touch anybody else's row, and
-- `celebrated_at IS NULL` makes it idempotent — a retry after a dropped
-- connection cannot move a timestamp that is already set.
--
-- `entity_type = 'profile'` because an `org_member` award belongs to somebody
-- with no app account, who has no overlay to be shown.

CREATE OR REPLACE FUNCTION mark_achievements_celebrated(p_ids UUID[])
RETURNS VOID AS $$
BEGIN
  IF auth.uid() IS NULL OR p_ids IS NULL OR array_length(p_ids, 1) IS NULL THEN
    RETURN;
  END IF;

  UPDATE member_achievements
     SET celebrated_at = NOW()
   WHERE entity_type   = 'profile'
     AND entity_id     = auth.uid()
     AND achievement_id = ANY(p_ids)
     AND celebrated_at IS NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION mark_achievements_celebrated(UUID[]) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION mark_achievements_celebrated(UUID[]) TO authenticated;

-- ── §4. Verification ───────────────────────────────────────────────────────
-- Every status column must read OK.

SELECT 'celebrated_at exists' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'member_achievements'
  AND column_name = 'celebrated_at';

SELECT 'no award left uncelebrated by the backfill' AS check,
       COUNT(*) AS still_null,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM member_achievements
WHERE celebrated_at IS NULL;

SELECT 'clients still cannot write the table directly' AS check,
       string_agg(privilege_type, ', ') AS granted,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
  AND table_name = 'member_achievements'
  AND grantee IN ('anon', 'authenticated')
  AND privilege_type IN ('INSERT', 'UPDATE', 'DELETE');

SELECT 'mark_achievements_celebrated is executable' AS check,
       CASE WHEN has_function_privilege(
              'authenticated', 'mark_achievements_celebrated(uuid[])', 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;
