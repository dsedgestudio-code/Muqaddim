# Muqaddim — handover

Flutter + Supabase + Riverpod + GoRouter. Org app for Islami Jamiyat Talaba.
State as of **2026-08-27**, end of the Walls + Attendance + Waiting session.
`flutter analyze` clean, **457 tests green**, 18 preview goldens rendering.

**Schema current through `99v`; nothing is pending on the owner.**

> Your memory files carry the durable rules — SQL patch order, the design
> system, roster-vs-ledger paging, the Finance control-surface decision. This
> file is the session state that is not in them, and **what not to redo**.

---

## 0. READ THIS BEFORE TOUCHING ANYTHING

### The schema is fully up to date — every patch through 99v is applied

`99r_circle_ledger.sql`, `99s_avatars.sql` and `99t_wall.sql` were all applied
by the owner on 2026-08-27. **Do not re-run them speculatively.**

`99u_wall_announcements.sql` and `99v_attendance_and_org.sql` were applied by
the owner on 2026-08-27 and both verification blocks returned OK.

⚠️ **`99v` §2 REWRITES EXISTING DATA.** It back-fills `guest_count` from the
typed `attendance` figures on every programme already logged, then restates
every total from its parts. That is deliberate — see the section header — but
it is the only patch in this project that touches historical rows, so read its
`attendance = marked + guests` check before trusting anything downstream of it.

"Confirm email" has also been turned **off** in Supabase → Authentication →
Providers → Email, so `signUp` now returns a session and registration flows
straight into circle-picking. See §1 for why that mattered.

**After ANY future patch, read every `status` column in its verification
block.** A whole round-trip was lost in an earlier session because 99q's own
verification said `FAIL` and nobody read it.

⚠️ **Two grants are fragile against a replay.** If `99` or `99g` is ever
re-run, `profiles`'s column-list `GRANT UPDATE` reverts to `(full_name, phone)`
and every profile-picture save starts failing. **Re-run `99s` after any replay
of 99 or 99g** — its §4 checks for exactly this. Same class of hazard as
99a/99b, described in the memory file.

### The project is STILL not a git repo

`git rev-parse` fails; there is no `.git`. Given how much has been rewritten
across two sessions, `git init && git add -A && git commit` is worth doing
before the next change. It also unblocks CodeRabbit, which needs a repo *and*
the CLI — neither is present.

**This already cost something real:** `rudad_field.dart` pointed at git history
to find a deleted calibration tool. There was no history. The tool was simply
gone and had to be rebuilt.

---

## 1b. The 2026-08-27 walls + attendance session — DO NOT REDO

### Walls are the In-Charge's noticeboard (`99u`)

- `wall_insert`'s POCKET branch let any pocket member post; the circle branch
  had been narrowed in 99d §5 and the pocket one never was. Now IC-only on both.
- `mayPostToWall()` in `wall_actions.dart` mirrors the policy and gates every
  compose FAB. **One predicate, three screens** — a button RLS would refuse is
  the same trapdoor as a link the router guard rejects.
- `wall_post_responses` + `wall_rsvp_counts` view. `asks_rsvp` defaults FALSE:
  an "I'll be there" button under a subscriptions reminder teaches people the
  control is decoration.
- **Counts come from the grouped view, never an embed.** 200 members × 50 posts
  is 10,000 rows and PostgREST truncates at 1000 silently.
- Deleted the two dead `postToWall` methods still in the IC providers.

### Attendance is derived, not typed (`99v`)

`attendance = marked records + guest_count`, forced by triggers.

- **Attendance marking was POCKETS ONLY.** The roster was hardcoded to
  `entity_type = 'org_member'`, so a Circle In-Charge typed a headcount and
  nobody was ever named. `programRosterProvider` now follows the programme's
  scope and one screen covers circle, pocket and org.
- **Why a trigger and not a grant.** Revoking UPDATE on the column would be the
  `profiles` hazard again — a column-list GRANT is replaced by the next one, so
  a replay silently drops it. A BEFORE trigger that overwrites what the client
  sent cannot be undone by replaying anything.
- RSVPs pre-tick the roster **only when nothing has been marked yet**. Once real
  marks exist they are the record; a promise must never overwrite one.
- `prog_update` widened from `logged_by = auth.uid()` to `can_write_program(id)`
  — marking attendance and setting guests were two different permission sets for
  what is one act.

### The waiting screen, and two live trapdoors it exposed

- `dashboardFor` sends unplaced members back to `/waiting` (owner's call). The
  screen is now the same four bands as every other dashboard, with a three-step
  join tracker that states rejection instead of lying about it.
- ⚠️ **`/onboarding/circle` was a DEAD LINK for every signed-in user.** The whole
  `/onboarding` prefix counted as an auth route, so the redirect bounced them
  back. Both buttons leading there — the waiting tile and `MembershipBanner`'s
  "Find my circle" — did nothing. It needs a session to work at all.
- ⚠️ **Your own profile lived at `/member/profile`**, so the route guard refused
  it to every non-member role. It is `/profile` and shared now.

### Spelling: Roufka, not Roofka

Display strings only, `\bRoofka\b` — identifiers (`RoofkaEntry`,
`promoteToRoofka`, `isFinanceRoofka`) and the whole backend keep the old
spelling, on the owner's say-so.

---

## 1. What was done in the earlier Finance + Member + Wall session — DO NOT REDO

### Finance — rebuilt around "control surface, not report"

The dashboard stacked **seven bands of totals** (~30 figures, no hierarchy).
Now four bands: header → **position** (one balance + inflow/outflow bar) →
**cockpit** (six ledgers) → **what needs you**.

- **The health score is gone on purpose.** `finance_health_score` (99e:414)
  graded the same four things `preCloseChecks` already checks. A grade is not a
  task. `financeAttention` restates them as tappable rows plus budget overruns
  and collection gaps. **Every attention row must be actionable** or it belongs
  in the statement.
- **The monthly summary is GENERATED**, at `/finance/statement`. Loads nothing
  until the button is pressed. Reuses `monthly_report_full` + `buildReportPdf` +
  `shareMonthlyReport`, all of which already existed and were barely used.
  Carry-forward and year-to-date moved there.
- **New drill-ins** (all were dead ends): expense detail with the logged →
  reviewed → submitted → locked chain and a split-vs-parent reconciliation
  warning; `/finance/breakdown` (by circle and by category); muawein 12-month
  history where the gaps are the subject.
- **Circle is the primary axis** — the owner's model: pockets belong to
  circles. `circle_ledger` (99r) rolls pocket spend up to the parent and has a
  NULL-circle "org-level" bucket so the rows sum exactly to
  `finance_monthly_summary`.
- **Year strip** — twelve paired bars on the breakdown screen, tap to scrub.
  One axis. Colour pair validated colour-blind-safe (ΔE 17.0 protan light,
  20.9 dark, target 8).
- **Grouped expense ledger** — day headers with per-day subtotals, from
  `design_ref_07`. Reconciling is done a day at a time.
- **Budget rings** reusing `ProgressRing` (was private `_Ring`).
- **Deleted `ExpensesNotifier`** and four repo methods — zero consumers, and
  `fetchExpenses()` selected every expense ever with no filter or range.

### Member — dashboard rebuilt, gamification corrected

- **Band order was broken.** It was header → banner → announcement → Hadith →
  prayer times → streak → badges → programmes. **No cockpit at all**, and the
  streak — its progress card — sat sixth. Also rendered **prayer times twice**
  (`DashboardHeader` already has a strip).
- **THE GAMIFICATION WAS MEASURING THE WRONG THING.** See §3.
- New `Avatar` widget wrapping `IconMedallion`; profile screen's banned
  `CircleAvatar` replaced; tap your face to change it.

### Wall — CRUD, images, notifications

- `wall_posts` **had no UPDATE policy at all** — RLS denies by default, so
  every edit ever attempted was refused. 99t §2 adds one.
- Delete was permitted since 99 and `WallPostCard` had an `onDelete` hook, but
  **no screen ever passed it**. Built at both ends, connected at neither.
- `postToWall` existed twice; consolidated into `wall_provider.dart`.

### Auth — the register flow bug, root-caused

`signUp`'s result was **discarded**. With "Confirm email" on (Supabase default)
it returns no session, so `auth.uid()` is NULL and: `circles_select_all` returns
zero rows (circles "don't exist"), `circle_join_requests` insert can never
succeed, and `/waiting` bounces to `/login`. One omission, all three symptoms.

**Confirm email is now OFF**, so the happy path is live: register → session →
`/onboarding/circle`.

⚠️ **`LoginScreen.justRegistered` is NOT dead code.** It is the branch that
runs when `signUp` returns no session, and it looks unreachable now precisely
because the setting is off. Turning email confirmation back on — for a public
launch, say — makes it the only thing standing between a new member and a
silent bounce to a sign-in form with no explanation. Leave it.

### Rudad — calibration screen rebuilt, circle survey applied

`/nazim/rudad-calibration`. Pinch-zoom, tap, nudge (coarse 0.02 / fine 0.005 /
hair 0.001), Copy Dart. Circle template re-surveyed 2026-08-27 and applied —
**82 fields, id sets diffed as identical before pasting**. Pocket unchanged.

### Library — audited, mostly clean

No dark-mode traps, no hand-branched `isDark`, capsule clearance correct, loans
properly paged. Fixed the last three bare `AppBar`s (two on error/loading
paths) and a bare `Icon` in a ListTile.

---

## 2. Behaviour changes that were deliberate

**Tapping an expense opens the RECORD, not the editor.** Finance's job is
reviewing. Edit is one tap further in. **EXCEPT in the Nazim's overlay**, where
`/finance/...` is a path their router guard refuses — there the tap stays on
the editor.

**Actions are hidden from viewers who cannot perform them.** `aanat_tab` still
had the dead-tap bug the earlier session fixed in `fund_tab` and
`special_causes_tab`: `_logOne` early-returned for a Nazim, so rows looked
tappable and did nothing.

**The member header never says "0 programmes · 0 badges".** Being told three
times you have done nothing is the state every new member starts in. It reads
"Welcome — your first gathering starts it all".

---

## 3. Traps — hard-won, do not rediscover

### A childless `ColoredBox` in a `Row` collapses to ZERO height
`Row`'s default `crossAxisAlignment: center` passes **loose** vertical
constraints, and a childless box takes `constraints.smallest`. Every bar in the
app hit this: the flow bar reserved its 10pt and drew nothing.
**Use `CrossAxisAlignment.stretch`.**

### `AppTextStyles.number*` bake `colorTextPrimary` (navy)
Bare use is **invisible in dark mode**. Always
`.copyWith(color: context.textPrimary)`.

### `context.hairline` as a track colour reads as FULL in dark
It is a saturated blue. An empty progress bar rendered as a solid band, so a
brand-new member's zero progress looked complete. **Use `context.insetSurface`
for a groove inside a card.**

### `profiles` is granted UPDATE **column by column**
`GRANT UPDATE (full_name, phone) ON profiles` — 01_hardening §44, re-issued by
99 §326, 99 §861 and 99g §209. **Adding a column does not make it writable**,
and a GRANT of a column list *replaces* the previous list. 99s §3a extends it to
`avatar_url`; **replaying 99 or 99g silently drops it again.** 99s §4 checks.

### A verification block must not be able to abort the patch it verifies
99r originally failed with `42P01` on a cross-check against a view. Postgres
resolves relation names at **parse time**, so a `CASE` guard does not help — the
whole script aborts, and the Supabase editor's single transaction rolls back the
DDL that was fine. **Use `to_regclass` + dynamic `EXECUTE`.**

### `check` is a RESERVED WORD in Postgres
Legal as an `AS` alias (which every verification block uses), illegal as a
column name in `CREATE TABLE`.

### `perl -pi` and heredocs mangle `${...}` and backticks
This bit **three times** in one session, silently producing valid Dart with
empty interpolations. **Use the Edit tool for anything containing `${}`.**

### This org's ordinary month is SEVEN DIGITS
Two PKR figures side by side overflowed a 320dp card by 264px. Layout-test money
rows at 320dp × 1.6 with **millions, not thousands**.

### Preview goldens can be structurally blind
The Finance golden looked right while the real app was wrong, because the
preview rendered `DashboardHeader` directly and the app wrapped it in a
redundant `AppHeader`. **A screenshot from the owner's device caught what the
harness could not.** Ask for them.

---

## 4. Regression tests — 427 green

Existing: `bottom_nav_test` (97 role × width × tab), `layout_overflow_test`
(320/360dp × 1.0/1.3/1.6 — now includes `FinancePositionCard` and
`FinanceAttentionRow`), `nav_capsule_clearance_test` (source scan).

New this session:
- `test/core/expense_grouping_test.dart` — day subtotals must sum to the month
  total, or the screen contradicts itself.
- `test/core/rudad_field_geometry_test.dart` — a hand survey's failure family:
  boxes off the page, buried under each other (**by area, ≥25%** — an
  any-overlap check flags 24 harmless 2px grazes), collapsed, duplicate ids.

⚠️ **Verify a new test actually fails on the bug before trusting it.** Both new
tests above were deliberately broken to confirm they catch it.

**To SEE a design change:**
`flutter test --update-goldens --tags preview test/design_preview_test.dart`
→ `test/preview/*.png`. Ordinary runs need `--exclude-tags preview`.

---

## 5. What is left

### ⚠️ OWNER FLAG 1 — walls must be IN-CHARGE ONLY

**This contradicts what currently ships and is the next job.**

All walls — circle, pocket, bazm — should have **CRUD restricted to the
In-Charge**. Everyone else receives it as an **announcement** with
**interactive notifications** ("I'll attend" and similar responses).

Current state: `wall_insert` (99d §5) already restricts CIRCLE walls to
IC/Nazim, but **pocket walls allow any pocket member**, and `pocket_wall_screen`
shows a compose FAB to everyone. That needs narrowing in SQL *and* UI.

The interactive-notification part is entirely new: `in_app_notifications` has
`type` and a `data` JSONB but no response column, and `99t`'s `trigger_wall_notify`
writes a plain `wall_post` notification. An RSVP needs a response table or a
`data`-backed action, plus a UI for it.

### ⚠️ OWNER FLAG 2 — member experience still not good enough

The owner has registered a new member account specifically to review it and
**will send feedback**. Do not guess at this — wait for the review. The band
order, gamification units and avatar are fixed; the *feel* is not signed off.

### Also open

| | |
|---|---|
| **Unreproduced overflows** | `92px right` / `42px bottom` reported in console. Sweeps green at 320–412dp × 1.0–1.6. **Need the screen name from the terminal.** |
| **Bare `AppBar`s** | Six remain: `bazm_pocket_detail`, `circle_detail_screen`, `pocket_detail_screen`, and three rudad screens. |
| **Reconciliation** | Nothing checks computed balance against cash in hand. The strongest control at millions-scale; needs a table. |
| **Large-entry flag** | Auto-flag any single expense over PKR X for the Nazim. ~10 lines. |
| **Gaps-first Aanat** | The collection screen shows who paid; the work is chasing who has not. |
| **Adhan playback** | `assets/audio/adhan_full.mp3` bundled, referenced by nothing, no audio package. |

### Open decision — needs the owner

`circle_detail_screen` / `pocket_detail_screen` list **`Profile`** objects, not
`OrgMember`, so they cannot reuse `MemberDetailScreen`. Build a second
profile-shaped detail screen, or unify the models. **Ask before building either.**

---

## 6. Owner's brief

> Elegant, minimal, a wow effect. Moderately Islamic — not over the top, not too
> plain. Premium enough that someone thinks "five to ten thousand dollars". No
> random designs — one system everywhere.
>
> "The database is rich and the UI is even richer, with the UX being so simple
> that nothing is overlooked."

`design_ref_11.jpg` (IQRA) is the structural ancestor. Every dashboard is four
bands, fixed order: **header → progress card → cockpit grid → activity feed**.
A role with nothing for a band drops the band rather than reordering.
**Finance was the only dashboard with an app bar over the hero; that is fixed —
do not reintroduce one.**

`design_ref_07/08.jpg` are the fintech kit the ledger and year strip came from.
**Take structure from them, never palette** — they are green-on-charcoal.

`design_refs/light mode.jpg` and `dark mode.jpg` are the palette authority and
both match `theme.dart` exactly. Light `03045E / 0077B6 / 00B4D8 / 90E0EF /
CAF0F8`; dark `2078CF / 0E4EB2 / 011F65 / 020C47 / 000521`.

**Any frontend change must go through `/impeccable:impeccable`** — the owner
asked for this explicitly. Chart work must load the `dataviz` skill first and
run its palette validator.

**Do not touch the backend** beyond the SQL files.

---

## 7. Gotchas that cost time

- **Use the Edit tool, not `perl -pi` or heredocs**, for anything with `${...}`,
  backticks or apostrophes. Three separate manglings this session.
- **Grep for an existing table/policy before writing a new one.** `CREATE TABLE
  IF NOT EXISTS` silently no-ops.
- **Import prefixes**: derive them from the file's existing `app/theme.dart`
  import rather than counting path depth.
- **PostgREST embeds on `expenses` need the FK hint.** Two FKs to `profiles`, so
  a bare `profiles(full_name)` fails the WHOLE query. The four ambiguous tables
  are `expenses`, `tasks`, `circle_join_requests`, `pocket_to_circle_requests`.
  `programs` has ONE profiles FK and needs no hint.
- **Never dispose a controller after `await showModalBottomSheet`.** Use
  `TextFormField(initialValue:)` + `onChanged`.
- **Guard a migration on the state you want to LEAVE**, not the state you want
  to reach. Idempotent is not the same as convergent.
