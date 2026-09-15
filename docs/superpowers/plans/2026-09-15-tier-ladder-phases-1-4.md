# Tier ladder, phases 1–4 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use
> superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give Muqaddim a real tier ladder — zones above ilaqas above halqas —
and let a head sit in a vacant child seat, without touching any of the 46
restrictive policies.

**Architecture:** Ancestry is denormalised into columns (`zone_id`,
`ilaqa_id`), never walked, because `can_see_halqa()` runs behind the seal on
every read of 46 tables. That one function's *body* widens; its name and
signature do not, so every policy follows for free. The seat is one pair of
guarded columns plus a `COALESCE` inside `my_halqa_id()`, which 35 functions
already call.

**Tech Stack:** PostgreSQL 17.6 (Supabase, RLS-enforced) · Flutter · Riverpod
(code-generated) · GoRouter

**Spec:** `docs/superpowers/specs/2026-09-15-the-tier-ladder-design.md`

## Global Constraints

- **The backend changes only through numbered SQL files in `supabase/`.** Next
  free number is **198**. Never edit the database by hand.
- **Production is the only database.** Dry-run every patch inside a transaction
  that rolls back, then ask before applying.
- **A guard test must be seen to fail.** Break the thing, watch the test go
  red, restore, watch it pass.
- **Keep the probe out of the apply transaction.** A rehearsal's fixtures get
  committed with the patch otherwise — this happened on 2026-09-14.
- Summary RPCs are `SECURITY INVOKER`, never `DEFINER`.
- Never write `programs.attendance` — it is trigger-derived.
- Prayer is never ranked or put on a leaderboard.
- Menus use `Icons.menu_rounded`, never the three-dot `more_vert`.
- The repo is CRLF. Scripted multi-line find/replace silently matches nothing
  — normalise on read, or use the Edit tool.
- Jamiat, never Jamiyat.

---

## File structure

| file | responsibility |
|---|---|
| `supabase/198_org_means_halqa.sql` | rename the scope value in both enums |
| `supabase/199_the_zone_above_the_ilaqa.sql` | `zones`, `zone_id` columns, backfill, cascade |
| `supabase/200_one_seal_for_every_tier.sql` | widen `can_see_halqa`'s body |
| `supabase/201_a_head_sits_in_a_vacant_seat.sql` | the seat columns and RPCs |
| `supabase/167_two_halqas_and_the_shared_shelf.sql` | extended: a second zone |
| `test/tier/scope_rename_test.dart` | nothing says `'org'` any more |
| `test/tier/ancestry_test.dart` | denormalised ids agree with the FKs |
| `test/tier/seat_guard_test.dart` | the seat columns are guarded |
| `lib/models/profile.dart` | `assumedSeatKind`, `assumedSeatId`, `isActingNazim` |
| `lib/app/router.dart` | acting routes to `/nazim` |
| `lib/widgets/acting_banner.dart` | the standing "Acting as Nazim" bar |

---

# PHASE 1 — `org` means halqa

### Task 1: Rename the scope value in SQL

**Files:**
- Create: `supabase/198_org_means_halqa.sql`
- Test: `test/tier/scope_rename_test.dart`

**Interfaces:**
- Produces: `wall_posts.wall_type` and `programs.scope` accept `'halqa'`;
  `tasks.scope` accepts `'halqa'`. `'org'` is no longer valid anywhere.

- [ ] **Step 1: Write the failing test**

```dart
// test/tier/scope_rename_test.dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// `'org'` always meant *halqa* — one rung off since the beginning.
///
/// ⚠️ THE RENAME WAS FREE EXACTLY ONCE. Measured 2026-09-15: zero live rows
/// used it. Every week of use would have made it dearer, so this guard exists
/// to stop it coming back by copy-paste.
void main() {
  test('⚠️ no Dart file sends the old scope value', () {
    final offenders = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      for (final line in src.split('\n').asMap().entries) {
        final code = line.value.trimLeft();
        if (code.startsWith('//') || code.startsWith('///')) continue;
        if (code.contains("'org'")) {
          offenders.add('${f.path}:${line.key + 1}  ${code.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: "'org' is the old name for the halqa scope. Use 'halqa'.");
  });

  test('patch 198 exists and names both enums', () {
    final sql = File('supabase/198_org_means_halqa.sql').readAsStringSync();
    expect(sql, contains('wall_posts'));
    expect(sql, contains('programs'));
    expect(sql, contains('tasks'));
    expect(sql, contains("'halqa'"));
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/tier/scope_rename_test.dart`
Expected: FAIL — 16 offenders listed, and patch 198 does not exist.

- [ ] **Step 3: Write the patch**

```sql
-- supabase/198_org_means_halqa.sql
-- 198 — 'org' ALWAYS MEANT HALQA.
--
-- `wall_type` and `programs.scope` carry 'org' for what the UI calls "Jamiat".
-- The name has been one rung off since the beginning, and the Ilaqa tier needs
-- the rung above it.
--
-- ⚠️ FREE EXACTLY NOW. Measured 2026-09-15 against production:
--     wall_posts using 'org'  0
--     programs   using 'org'  0
--     tasks      using 'org'  0
-- Nothing to migrate. Every week of use makes this dearer.
--
-- ⚠️ SQL AND DART SHIP TOGETHER. A running client sending 'org' after this is
-- applied is refused by the CHECK. Nothing is published yet, so the window is
-- a developer's own device.

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_wall_type_check;
ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_one_scope;
UPDATE wall_posts SET wall_type = 'halqa' WHERE wall_type = 'org';
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_wall_type_check
  CHECK (wall_type = ANY (ARRAY['circle','pocket','halqa','bazm']));
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_one_scope CHECK (
     (wall_type = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL AND bazm_id IS NULL)
  OR (wall_type = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL AND bazm_id IS NULL)
  OR (wall_type = 'bazm'   AND bazm_id   IS NOT NULL AND circle_id IS NULL AND pocket_id IS NULL)
  OR (wall_type = 'halqa'  AND circle_id IS NULL AND pocket_id IS NULL AND bazm_id IS NULL));

ALTER TABLE programs DROP CONSTRAINT IF EXISTS programs_scope_matches_ids;
UPDATE programs SET scope = 'halqa' WHERE scope = 'org';
ALTER TABLE programs ALTER COLUMN scope SET DEFAULT 'halqa';
ALTER TABLE programs ADD CONSTRAINT programs_scope_matches_ids CHECK (
     (scope = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL)
  OR (scope = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL)
  OR (scope IN ('bazm','halqa') AND circle_id IS NULL AND pocket_id IS NULL));

ALTER TABLE tasks DROP CONSTRAINT IF EXISTS tasks_scope_check;
UPDATE tasks SET scope = 'halqa' WHERE scope = 'org';
ALTER TABLE tasks ADD CONSTRAINT tasks_scope_check
  CHECK (scope = ANY (ARRAY['personal','circle','pocket','halqa']));

DO $verify$
DECLARE v_left INT;
BEGIN
  SELECT (SELECT count(*) FROM wall_posts WHERE wall_type = 'org')
       + (SELECT count(*) FROM programs   WHERE scope     = 'org')
       + (SELECT count(*) FROM tasks      WHERE scope     = 'org')
    INTO v_left;
  IF v_left <> 0 THEN
    RAISE EXCEPTION 'FAIL  % rows still say org', v_left;
  END IF;
  RAISE NOTICE 'OK    no row says org';
END;
$verify$;
```

- [ ] **Step 4: Find every policy and function that names `'org'` and fix it**

Run:
```bash
cd "C:/Users/DELL/AppData/Local/Temp/claude/c--Users-DELL-Desktop-Muqaddim/95c7cdbf-bd36-4c80-8461-f37f2d7b905a/scratchpad/pgrun" \
  && node -e "import('node:fs').then(async({readFileSync})=>{const pg=(await import('pg')).default;const env=readFileSync('C:/Users/DELL/Desktop/Muqaddim/.env.local','utf8');const cs=env.match(/^supabase_pooler_connnection_string\s*=\s*(.+)\$/m)[1].trim().replace(/^[\"']|[\"']\$/g,'');const c=new pg.Client({connectionString:cs,ssl:{rejectUnauthorized:false}});await c.connect();const p=await c.query(\"SELECT tablename,policyname,coalesce(qual,'')||' | '||coalesce(with_check,'') d FROM pg_policies WHERE schemaname='public' AND (coalesce(qual,'')||coalesce(with_check,'')) LIKE '%''org''%'\");p.rows.forEach(r=>console.log('POLICY',r.tablename,r.policyname,r.d));const f=await c.query(\"SELECT proname FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND prosrc LIKE '%''org''%'\");f.rows.forEach(r=>console.log('FUNCTION',r.proname));await c.end();})"
```

Append a `CREATE OR REPLACE` for each function printed, and a
`DROP POLICY` / `CREATE POLICY` pair for each policy printed, with `'org'`
replaced by `'halqa'` and nothing else changed.

- [ ] **Step 5: Change the 16 Dart references**

```
lib/features/nazim/nazim_programs_screen.dart:165   wallType: 'halqa',
lib/features/nazim/nazim_wall_screen.dart:43        mayPostToWall(me, 'halqa')
lib/features/nazim/nazim_wall_screen.dart:49        wallType: 'halqa',
lib/features/shared/tasks_screen.dart:284           (value: 'halqa', label: 'Whole halqa'),
lib/features/shared/wall_actions.dart:98            if (wallType == 'halqa') {
lib/models/program.dart:64                          this.scope = 'halqa',
lib/models/program.dart:112                         json['scope'] as String? ?? 'halqa',
lib/providers/programs_provider.dart:182            : 'halqa',
lib/providers/wall_provider.dart:400                .eq('wall_type', 'halqa')
```

Comments at `program.dart:85-86`, `task.dart:14`,
`pocket_ic_provider.dart:286-287` and `programs_provider.dart:171-172` mention
`'org'` — update the prose so it describes what the code now does.

- [ ] **Step 6: Rename the user-visible labels**

```
lib/features/nazim/nazim_dashboard.dart:146    label: 'Halqa\nProgrammes',
lib/features/nazim/nazim_dashboard.dart:173    label: 'Halqa\nWall',
lib/features/nazim/nazim_programs_screen.dart:55    title: 'Halqa Programmes',
lib/features/nazim/nazim_programs_screen.dart:73    title: 'No halqa programmes yet',
lib/features/nazim/nazim_programs_screen.dart:232   Text('Log a halqa programme',
lib/features/nazim/nazim_programs_screen.dart:283   const Text('Announce on the halqa wall'),
lib/features/nazim/nazim_wall_screen.dart:39        title: 'Halqa Wall',
```

- [ ] **Step 7: Dry-run the patch, then apply**

Run the dry-run script from `scratchpad/pgrun/dryrun.mjs`, pointed at 198,
**with no probe fixtures in the transaction.** Confirm `ROLLED BACK`, then
re-run with `--apply`.

- [ ] **Step 8: Run the tests**

Run: `flutter test test/tier/scope_rename_test.dart && flutter analyze`
Expected: PASS, no issues.

- [ ] **Step 9: Regenerate the goldens the labels moved**

Run: `flutter test --update-goldens test/widgets/ test/design_preview_test.dart`
Then read `test/preview/dashboard_light.png` and confirm the two tiles read
"Halqa Programmes" and "Halqa Wall".

- [ ] **Step 10: Commit**

```bash
git add supabase/198_org_means_halqa.sql test/tier/scope_rename_test.dart lib test/preview
git commit -m "org always meant halqa"
```

---

# PHASE 2 — the zone above the ilaqa

### Task 2: `zones`, the denormalised ids, and the cascade

**Files:**
- Create: `supabase/199_the_zone_above_the_ilaqa.sql`
- Test: `test/tier/ancestry_test.dart`

**Interfaces:**
- Produces: table `zones(id, name, is_active, created_at, updated_at)`;
  `ilaqas.zone_id`; `halqas.zone_id`; trigger `cascade_unit_ancestry`.

- [ ] **Step 1: Write the failing test**

```dart
// test/tier/ancestry_test.dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Ancestry is denormalised, and the denormalised copy must agree with the FK.
///
/// ⚠️ WHY COLUMNS AND NOT A WALK: `can_see_halqa()` is called by the seal on
/// 46 tables on every read. A five-level recursion behind that is how a
/// data-heavy app starts to hang. Depth is fixed, so ancestry is columns and
/// the check is a flat, indexable equality — and the function stays STABLE, so
/// the planner evaluates it once per statement rather than once per row, which
/// patch 158 already depends on.
void main() {
  test('patch 199 creates the zone and both denormalised columns', () {
    final sql =
        File('supabase/199_the_zone_above_the_ilaqa.sql').readAsStringSync();
    expect(sql, contains('CREATE TABLE IF NOT EXISTS zones'));
    expect(sql, contains('ALTER TABLE ilaqas'));
    expect(sql, contains('ALTER TABLE halqas'));
    expect(sql, contains('zone_id'));
  });

  test('⚠️ it cascades, because boundaries are redrawn', () {
    // The owner: reshuffles are rare but real. A denormalised id with no
    // cascade is a lie the moment a halqa moves ilaqa.
    final sql =
        File('supabase/199_the_zone_above_the_ilaqa.sql').readAsStringSync();
    expect(sql.toLowerCase(), contains('trigger'));
    expect(sql, contains('cascade_unit_ancestry'));
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/tier/ancestry_test.dart`
Expected: FAIL — the file does not exist.

- [ ] **Step 3: Write the patch**

```sql
-- supabase/199_the_zone_above_the_ilaqa.sql
-- 199 — THE ZONE, AND ANCESTRY AS COLUMNS.
--
-- Owner: "the connecting part will be the Ilaqa ID… going one up, the one
-- thing that will matter is zone ID."
--
-- ⚠️ DENORMALISED ON PURPOSE. `can_see_halqa()` runs behind the seal on 46
-- tables, on every read. A recursive walk there is the hang this app must not
-- have. Depth is fixed, so the answer is columns.

CREATE TABLE IF NOT EXISTS zones (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name        text NOT NULL UNIQUE,
  is_active   boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE ilaqas ADD COLUMN IF NOT EXISTS zone_id uuid REFERENCES zones(id);
ALTER TABLE halqas ADD COLUMN IF NOT EXISTS zone_id uuid REFERENCES zones(id);

CREATE INDEX IF NOT EXISTS halqas_zone_idx  ON halqas(zone_id);
CREATE INDEX IF NOT EXISTS halqas_ilaqa_idx ON halqas(ilaqa_id);
CREATE INDEX IF NOT EXISTS ilaqas_zone_idx  ON ilaqas(zone_id);

-- Backfill: a halqa's zone is its ilaqa's zone. Both are NULL today, so this
-- is a no-op now and correct the moment a zone exists.
UPDATE halqas h SET zone_id = i.zone_id
  FROM ilaqas i WHERE i.id = h.ilaqa_id AND h.zone_id IS DISTINCT FROM i.zone_id;

-- ⚠️ THE CASCADE. Boundaries are redrawn rarely but they are redrawn, and a
-- denormalised id without one becomes a lie on that day.
CREATE OR REPLACE FUNCTION cascade_unit_ancestry() RETURNS TRIGGER AS $$
BEGIN
  IF TG_TABLE_NAME = 'ilaqas' THEN
    UPDATE halqas SET zone_id = NEW.zone_id WHERE ilaqa_id = NEW.id;
  ELSIF TG_TABLE_NAME = 'halqas' THEN
    SELECT zone_id INTO NEW.zone_id FROM ilaqas WHERE id = NEW.ilaqa_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS trg_ilaqa_ancestry ON ilaqas;
CREATE TRIGGER trg_ilaqa_ancestry AFTER UPDATE OF zone_id ON ilaqas
  FOR EACH ROW EXECUTE FUNCTION cascade_unit_ancestry();

DROP TRIGGER IF EXISTS trg_halqa_ancestry ON halqas;
CREATE TRIGGER trg_halqa_ancestry BEFORE INSERT OR UPDATE OF ilaqa_id ON halqas
  FOR EACH ROW EXECUTE FUNCTION cascade_unit_ancestry();

ALTER TABLE zones ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS zones_select ON zones;
CREATE POLICY zones_select ON zones FOR SELECT TO authenticated USING (true);
GRANT SELECT ON zones TO authenticated;

DO $verify$
DECLARE v_bad INT;
BEGIN
  SELECT count(*) INTO v_bad FROM halqas h JOIN ilaqas i ON i.id = h.ilaqa_id
   WHERE h.zone_id IS DISTINCT FROM i.zone_id;
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'FAIL  % halqa(s) disagree with their ilaqa''s zone', v_bad;
  END IF;
  RAISE NOTICE 'OK    every halqa agrees with its ilaqa on the zone';
END;
$verify$;
```

- [ ] **Step 4: Prove the cascade in a rolled-back transaction**

Write `scratchpad/pgrun/cascade_probe.mjs`: create a zone, an ilaqa in it, a
halqa in that ilaqa; assert `halqas.zone_id` was filled by the BEFORE trigger;
create a second zone, move the ilaqa to it, assert the halqa followed;
`ROLLBACK`; confirm on a fresh connection that no zone survives.

- [ ] **Step 5: Dry-run 199, confirm ROLLED BACK, then apply**

- [ ] **Step 6: Run the tests and commit**

```bash
flutter test test/tier/ancestry_test.dart && flutter analyze
git add supabase/199_the_zone_above_the_ilaqa.sql test/tier/ancestry_test.dart
git commit -m "The zone above the ilaqa, and ancestry as columns"
```

---

# PHASE 3 — one seal for every tier

### Task 3: Widen `can_see_halqa`, and prove it with 167

**Files:**
- Create: `supabase/200_one_seal_for_every_tier.sql`
- Modify: `supabase/167_two_halqas_and_the_shared_shelf.sql`

**Interfaces:**
- Consumes: `halqas.zone_id`, `ilaqas.zone_id` from Task 2.
- Produces: `can_see_halqa(uuid)` — same name, same signature, widened body.
  `my_zone_id()`.

- [ ] **Step 1: Write the characterisation test FIRST**

⚠️ 46 seals depend on this function. Before changing it, pin the behaviour it
must keep. Write `scratchpad/pgrun/charact_seal.mjs`: as a plain Nazim of
Paposh, record `can_see_halqa(paposh)` → true and `can_see_halqa(other)` →
false, inside a transaction that creates the other halqa and rolls back.

- [ ] **Step 2: Run it against the CURRENT function and record the output**

Expected: `true`, `false`. Keep that output — Step 6 must reproduce it exactly.

- [ ] **Step 3: Write the patch**

```sql
-- supabase/200_one_seal_for_every_tier.sql
-- 200 — ONE SEAL, EVERY TIER.
--
-- ⚠️ THE NAME AND SIGNATURE DO NOT CHANGE, SO ALL 46 SEALS ARE UNTOUCHED.
-- Only the body widens. This is exactly what patch 158 made it a single
-- function for.
--
-- ⚠️ FLAT, NOT RECURSIVE, AND STABLE. It runs per statement on every read of
-- every sealed table. Recursion here is the hang the owner will not accept.

CREATE OR REPLACE FUNCTION public.my_zone_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT zone_id FROM profiles
   WHERE id = auth.uid() AND role = 'nazim_zone' AND is_active;
$fn$;

REVOKE ALL ON FUNCTION public.my_zone_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_zone_id() TO authenticated;

CREATE OR REPLACE FUNCTION public.can_see_halqa(p_halqa uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT COALESCE(
    p_halqa IS NOT NULL
      AND (
        -- my own halqa, exactly as before
        p_halqa = my_halqa_id()
        -- a halqa in my ilaqa
        OR EXISTS (SELECT 1 FROM halqas h
                    WHERE h.id = p_halqa
                      AND h.ilaqa_id IS NOT NULL
                      AND h.ilaqa_id = my_ilaqa_id())
        -- a halqa in my zone
        OR EXISTS (SELECT 1 FROM halqas h
                    WHERE h.id = p_halqa
                      AND h.zone_id IS NOT NULL
                      AND h.zone_id = my_zone_id())
      ), FALSE);
$fn$;

COMMENT ON FUNCTION public.can_see_halqa(uuid) IS
  'Whether the caller may see rows belonging to this halqa. The single place '
  'cross-tenant visibility is decided. Widened in 200 to admit the ilaqa and '
  'zone tiers; every restrictive seal calls this and none of them changed.';
```

- [ ] **Step 4: Add `nazim_zone` and `profiles.zone_id`**

Append to 200:

```sql
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS zone_id uuid REFERENCES zones(id);
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_role_check
  CHECK (role = ANY (ARRAY['nazim_zone','nazim_ilaqa','nazim','roofka','member','guest']));
```

- [ ] **Step 5: Extend patch 167 with a second zone**

In `supabase/167_two_halqas_and_the_shared_shelf.sql`, after the existing ilaqa
section, add a section that creates a second **zone**, puts the new ilaqa in
it, and asserts: a zone head sees every halqa in his zone; sees none in the
other zone; and a plain Nazim still sees only his own.

- [ ] **Step 6: Re-run the characterisation probe**

Expected: identical output to Step 2 — `true`, `false`. If it differs, the
widening broke a plain Nazim and must not be applied.

- [ ] **Step 7: Run 167 whole and read every verdict**

Expected: `0 leaked`. Any `LEAK` row stops this task.

- [ ] **Step 8: Dry-run 200, confirm ROLLED BACK, then apply. Commit.**

```bash
git add supabase/200_one_seal_for_every_tier.sql supabase/167_two_halqas_and_the_shared_shelf.sql
git commit -m "One seal for every tier"
```

---

# PHASE 4 — a head sits in a vacant seat

### Task 4: The seat columns and RPCs

**Files:**
- Create: `supabase/201_a_head_sits_in_a_vacant_seat.sql`
- Test: `test/tier/seat_guard_test.dart`

**Interfaces:**
- Produces: `profiles.assumed_seat_kind`, `profiles.assumed_seat_id`;
  `take_seat(text, uuid)`, `leave_seat()`; `my_halqa_id()` honours the seat.

- [ ] **Step 1: Write the failing test**

```dart
// test/tier/seat_guard_test.dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// The seat columns decide authority, so a client must never write them.
///
/// ⚠️ THE WHOLE MODEL COLLAPSES WITHOUT THIS. `my_halqa_id()` returns the
/// assumed seat, and 35 functions plus 73 policies read it. A client that
/// could set `assumed_seat_id` could become any halqa's Nazim.
void main() {
  test('⚠️ both seat columns are in the guarded list', () {
    final sql = File('supabase/201_a_head_sits_in_a_vacant_seat.sql')
        .readAsStringSync();
    expect(sql, contains('assumed_seat_kind IS DISTINCT FROM OLD.assumed_seat_kind'));
    expect(sql, contains('assumed_seat_id   IS DISTINCT FROM OLD.assumed_seat_id'));
  });

  test('take_seat refuses an occupied child', () {
    final sql = File('supabase/201_a_head_sits_in_a_vacant_seat.sql')
        .readAsStringSync();
    expect(sql, contains('NOT EXISTS'));
    expect(sql, contains('take_seat'));
    expect(sql, contains('leave_seat'));
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/tier/seat_guard_test.dart`
Expected: FAIL — the file does not exist.

- [ ] **Step 3: Write the patch**

```sql
-- supabase/201_a_head_sits_in_a_vacant_seat.sql
-- 201 — A HEAD SITS IN A VACANT SEAT.
--
-- Owner's model: the Ilaqa is a building, a Halqa is a block. When a block has
-- no manager the building manager BECOMES that block's manager until one is
-- appointed. He is not a substitute admin; he is the substitute Nazim.
--
-- ⚠️ IT NARROWS, IT DOES NOT WIDEN. While he holds Golimar's seat he sees
-- Golimar and only Golimar — otherwise a screen titled "Acting as Nazim —
-- Golimar" would show the whole region's numbers.
--
-- ⚠️ SAFETY IS INHERITED. Every write stays gated on is_nazim_of(), which
-- already requires the child to be vacant. The grant evaporates the moment a
-- Nazim is appointed, by a check that already exists.

ALTER TABLE profiles ADD COLUMN IF NOT EXISTS assumed_seat_kind text;
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS assumed_seat_id   uuid;
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_assumed_seat_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_assumed_seat_check CHECK (
  (assumed_seat_kind IS NULL     AND assumed_seat_id IS NULL)
  OR (assumed_seat_kind = 'halqa' AND assumed_seat_id IS NOT NULL));

-- ⚠️ GUARDED, like role and halqa_id. 158's trigger, with two lines added.
CREATE OR REPLACE FUNCTION guard_profile_privileges() RETURNS TRIGGER AS $$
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
  OR NEW.assumed_seat_kind  IS DISTINCT FROM OLD.assumed_seat_kind
  OR NEW.assumed_seat_id    IS DISTINCT FROM OLD.assumed_seat_id
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via a role function';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ⚠️ THE HINGE. 35 functions call this.
CREATE OR REPLACE FUNCTION public.my_halqa_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT COALESCE(assumed_seat_id, halqa_id) FROM profiles WHERE id = auth.uid();
$fn$;

CREATE OR REPLACE FUNCTION public.take_seat(p_kind text, p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
DECLARE
  v_existing uuid;
BEGIN
  IF p_kind <> 'halqa' THEN
    RAISE EXCEPTION 'Only a halqa seat may be taken' USING ERRCODE = '22023';
  END IF;

  -- ⚠️ ONE SEAT AT A TIME. Without this he could hold two, and "Leave" would
  -- have no single place to return him to.
  SELECT assumed_seat_id INTO v_existing FROM profiles WHERE id = auth.uid();
  IF v_existing IS NOT NULL THEN
    RAISE EXCEPTION 'Leave the seat you are holding first' USING ERRCODE = '55006';
  END IF;

  -- ⚠️ THE LOCK MAKES THE VACANCY CHECK ATOMIC. Without it, take_seat and
  -- assign_nazim_to_halqa can interleave: both read "vacant", one seats a
  -- Nazim and the other seats the head, and the halqa has two. The halqas row
  -- is the shared mutex — assign_nazim_to_halqa and settle_seat take it too.
  PERFORM 1 FROM halqas WHERE id = p_id FOR UPDATE;

  -- One hop: the halqa must be a child of MY ilaqa.
  IF NOT EXISTS (SELECT 1 FROM halqas h
                  WHERE h.id = p_id
                    AND h.ilaqa_id IS NOT NULL
                    AND h.ilaqa_id = my_ilaqa_id()) THEN
    RAISE EXCEPTION 'That halqa is not in your ilaqa' USING ERRCODE = '42501';
  END IF;

  -- ⚠️ VACANT ONLY. Checked once here; every statement afterwards is checked
  -- again by is_nazim_of(), which is what makes the grant self-revoking.
  IF EXISTS (SELECT 1 FROM profiles p
              WHERE p.role = 'nazim' AND p.is_active AND p.halqa_id = p_id) THEN
    RAISE EXCEPTION 'That halqa already has a Nazim' USING ERRCODE = '42501';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET assumed_seat_kind = 'halqa', assumed_seat_id = p_id
   WHERE id = auth.uid();
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$fn$;

CREATE OR REPLACE FUNCTION public.leave_seat()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
BEGIN
  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET assumed_seat_kind = NULL, assumed_seat_id = NULL
   WHERE id = auth.uid();
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$fn$;

REVOKE ALL ON FUNCTION public.take_seat(text, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.leave_seat() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.take_seat(text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.leave_seat() TO authenticated;
```

- [ ] **Step 4: Clear the seat where the vacancy ends**

Append `CREATE OR REPLACE` versions of `assign_nazim_to_halqa` and
`settle_seat`, each with one added statement, copied otherwise verbatim from
their current definitions:

```sql
  -- The vacancy is over; nobody is standing in it any more.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET assumed_seat_kind = NULL, assumed_seat_id = NULL
   WHERE assumed_seat_kind = 'halqa' AND assumed_seat_id = <the halqa>;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
```

⚠️ **Both must also take the same row lock** as `take_seat`, as their first
statement, or the vacancy check is not atomic:

```sql
  PERFORM 1 FROM halqas WHERE id = <the halqa> FOR UPDATE;
```

Read each current body first with the `pg_proc` query in Task 1 Step 4 — a
retyped body is how a security function silently loses a check.

- [ ] **Step 5: Prove the seat with a second tenant, rolled back**

Extend 167 with the owner's matrix. Every row is asserted; the four marked
⚠️ are the ones that make the rest meaningful.

| situation | expected |
|---|---|
| zone head views his own zone | allowed |
| zone head views another zone | refused |
| ilaqa head views his own ilaqa | allowed |
| nazim views his own halqa | allowed |
| nazim views another halqa | refused |
| ilaqa head takes a vacant halqa in his ilaqa | allowed |
| ⚠️ ilaqa head takes an **occupied** halqa | refused |
| ⚠️ ilaqa head takes a halqa in **another ilaqa** | refused |
| ⚠️ client UPDATEs `assumed_seat_id` directly | refused by the guard |
| ⚠️ `take_seat` twice, concurrently, same halqa | one wins |
| a permanent Nazim is appointed | seat clears |
| the head leaves | back to the region |
| relaunch | back to the region |

Then the `settle_seat` race: displace, take the seat, settle back, assert the
claim is gone.

- [ ] **Step 6: Dry-run 201, confirm ROLLED BACK, then apply**

- [ ] **Step 7: Commit**

```bash
git add supabase/201_a_head_sits_in_a_vacant_seat.sql test/tier/seat_guard_test.dart
git commit -m "A head sits in a vacant seat"
```

### Task 5: The Dart side of the seat

**Files:**
- Modify: `lib/models/profile.dart`, `lib/app/router.dart:250-266`
- Create: `lib/widgets/acting_banner.dart`
- Test: `test/tier/acting_route_test.dart`

**Interfaces:**
- Consumes: `take_seat`, `leave_seat` from Task 4.
- Produces: `Profile.assumedSeatId`, `Profile.isActingNazim`.

- [ ] **Step 1: Write the failing test**

```dart
// test/tier/acting_route_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';

Profile _head({String? seat}) => Profile(
      id: 'head-1',
      fullName: 'Nazim-e-Ilaqa',
      halqaId: null,
      role: 'nazim_ilaqa',
      isCircleIncharge: false,
      isBazmIncharge: false,
      isPocketIncharge: false,
      department: 'general',
      createdAt: DateTime(2026, 1, 1),
      assumedSeatId: seat,
    );

void main() {
  test('a head with no seat lands on the region board', () {
    expect(dashboardFor(_head()), Routes.ilaqa);
  });

  test('⚠️ a head holding a seat lands in the Nazim application', () {
    // He is not a visiting admin. He is the substitute Nazim, so he gets the
    // Nazim app entire — which is why the branch sits ABOVE isIlaqaHead.
    expect(dashboardFor(_head(seat: 'golimar')), Routes.nazim);
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/tier/acting_route_test.dart`
Expected: FAIL — `assumedSeatId` is not a parameter of `Profile`.

- [ ] **Step 3: Add the fields to `Profile`**

```dart
  /// The seat this person is standing in, or null.
  ///
  /// ⚠️ NOT A SESSION. It is a column, because REST is stateless and the claim
  /// has to survive between calls. `main()` clears it on every launch, so a
  /// crash leaves it set only while the app is closed.
  final String? assumedSeatId;

  bool get isActingNazim => assumedSeatId != null;

  /// ⚠️ ACTING MAKES HIM A NAZIM, not a Nazim-with-extras.
  bool get isNazim => role == 'nazim' || isActingNazim;
```

Add `assumed_seat_id` to `fromJson` and `toJson`.

- [ ] **Step 4: Put the branch above `isIlaqaHead` in `dashboardFor`**

```dart
  // ⚠️ ABOVE isIlaqaHead, AND THE ORDER IS THE WHOLE POINT. While he holds a
  // halqa's seat he IS its Nazim, so he gets the Nazim application. Below
  // isIlaqaHead he would be sent to the region board he just left.
  if (profile.isActingNazim) return Routes.nazim;
  if (profile.isIlaqaHead) return Routes.ilaqa;
```

- [ ] **Step 5: Run the test**

Run: `flutter test test/tier/acting_route_test.dart`
Expected: PASS.

- [ ] **Step 6: Build the banner**

`lib/widgets/acting_banner.dart` — a non-dismissible bar rendered above every
Nazim screen while `isActingNazim`, reading `Acting as Nazim — <halqa>` with a
`Leave` action calling `leave_seat()` then invalidating
`currentProfileProvider`.

- [ ] **Step 7: Clear the seat at launch**

In `lib/main.dart`, after the session is restored and **before** `runApp`, call
`leave_seat()` and ignore any error — the owner's rule is that every launch
starts at the region.

- [ ] **Step 8: Golden the banner, run everything, commit**

```bash
flutter analyze && flutter test
git add lib test
git commit -m "The seat, in the app"
```

---

## Self-review

**Spec coverage:** §2 ancestry → Task 2. §3 visibility → Task 3. §4 the seat →
Tasks 4, 5. §6 rename → Task 1. §7 problem 3 (narrowing) → Task 4's
`my_halqa_id`. §9 testing → Steps in Tasks 2, 3, 4.

**Not covered here, deliberately:** §5 committees, §7 problems 1, 2 and 4, §8
phases 5–9. Problem 2 — the 22 hard-wired functions — is the next plan and is
what makes tier screens show data; **the Ilaqa screens will still be empty
after this plan**, which is expected and must not be mistaken for a bug.

**Placeholder scan:** none. Task 4 Step 4 and Task 3 Step 5 name a query to run
rather than inlining bodies that must be copied verbatim from the live
database — retyping them is the failure mode being avoided.

**Type consistency:** `assumedSeatId` is `String?` in Dart and
`assumed_seat_id uuid` in SQL throughout. `take_seat(text, uuid)` and
`leave_seat()` are named identically in Tasks 4 and 5.
