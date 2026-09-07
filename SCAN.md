# Forensic scan — 2026-09-06

Run against the live project and the working tree at `f66a9d2`, after patches
137–149 and the caching, header, profile and ceremony work.

Every finding below was **probed, not reasoned**: role set, real sign-in, real
`TRUNCATE`, real function call. Where a claim rests on reading code alone it
says so.

Verified clean at the same time: no table without RLS; no `SECURITY DEFINER`
function missing a `search_path` pin; every route reachable and every screen
referenced; no stray `print`, `TODO` or hardcoded host in `lib/`; 807
unit/widget tests green and `flutter analyze` clean.

---

## 1 · Four of the seven roles have nobody in them — BLOCKING

**Severity:** BLOCKING for device testing · **Confidence:** HIGH, counted live

```
Nazim              1
Circle In-Charge   4
Pocket In-Charge   0
Bazm In-Charge     0
Finance            0
Library            0
plain members     17
```

Nobody holds Pocket In-Charge, Bazm In-Charge, Finance or Library. Those four
dashboards, and every screen behind them, **cannot be opened by anyone** —
not on a device, not in a test, not by the owner.

It also explains something already seen and half-diagnosed: when the nudge
composer was built, "Finance", "Library", "All Bazm In-Charges" and "All
Pocket In-Charges" each resolved to zero recipients. That was read at the time
as a quiet edge case. It is not an edge case; it is the state of the
organisation.

**Fix:** assign the four roles via `Nazim → Assign role` before testing.
`assign_role()` refuses a Bazm In-Charge with no Bazm (patch 131), so a Bazm
must exist first.

---

## 2 · Six of the seven logins in `.env.local` do not work — BLOCKING

**Severity:** BLOCKING · **Confidence:** HIGH, every account attempted against
`/auth/v1/token`

```
FAIL  nazim                 HTTP 400  Invalid login credentials
FAIL  circle IC             HTTP 400  Invalid login credentials
OK    pocket IC             HTTP 200
FAIL  finance               HTTP 400  Invalid login credentials
FAIL  Bazm IC               HTTP 400  Invalid login credentials
FAIL  normal member         HTTP 400  Invalid login credentials
FAIL  other circle member   HTTP 400  Invalid login credentials
```

Cross-referenced against `auth.users`:

- `admin@muqaddim.com` (recorded as the Nazim) **does not exist**. The real
  Nazim is `nazimpaposh@gmail.com`.
- `roofka2@gmail.com`, `roofka3@gmail.com`, `roofka4@gmail.com` — recorded as
  Bazm In-Charge, member and Finance — **do not exist at all**.
- `farooqzafar2007@gmail.com` exists but is `role=member`,
  `is_circle_incharge=false`. It is not a Circle In-Charge.
- `farooqzafar2047@gmail.com` is the one account that signs in, and it is
  `role=member`, `is_pocket_incharge=false`. **Not a Pocket In-Charge
  either** — so no label in that file currently describes what the account is.

**Fix:** the file is hand-maintained notes; correct it against the table above,
and reset the passwords that are wrong. Not done here: these are live
credentials and changing them is the owner's call.

---

## 3 · The integration suite has effectively never run — HIGH

**Severity:** HIGH · **Confidence:** HIGH, observed

`flutter test --tags integration` runs **1 test of 33** and prints
**"All tests passed"**.

That suite is the only thing that checks RLS isolation, the permission model,
derived totals and RPC shapes against the real database with real accounts. It
has been reporting success while checking almost nothing, for as long as the
credentials have been wrong.

⚠️ This is the exact hazard `dart_test.yaml` documents at the top of the file —
"a test run that cannot fail, which is worse than no test run" — reappearing
somewhere the author did not look. The comment is about `skip:` under a tag;
the same outcome arrived through credentials instead.

**Fix:** blocked on §2. Once the logins work the suite runs on its own.

---

## 4 · The skip message names the wrong cause — MEDIUM

**Severity:** MEDIUM · **Confidence:** HIGH, read and confirmed against the
observed behaviour

`Session.forRole` returns null for four different reasons — no `.env.local`,
no matching account label, **a rejected sign-in**, and a missing token — and
every caller reports the same sentence:

> `no <role> account in .env.local`

Six accounts ARE in `.env.local`. The parser finds all seven and the aliases
match the typos; the logins are what fail. The message sent this scan looking
at a regex that was working correctly.

**Fix:** distinguish the cases. "account not in .env.local" and "sign-in
refused for <email>" are different problems with different owners.

---

## 5 · A cached provider went stale where it matters — HIGH · FIXED

**Severity:** HIGH · **Confidence:** HIGH · **Status:** fixed in this pass

`cacheFor` was applied to 27 providers. Two are never invalidated by anything:
`currentMonthRudad` and `myAttendanceCount`.

`currentMonthRudad` backs the Nazim dashboard's "who has filed this month" —
the core oversight figure. Filing a Rudad invalidates `rudadNotifier`,
`rudadYear` and `rudadForPeriod`, but not this one; it is a standalone query,
not a view of those. And the dashboard's own pull-to-refresh invalidated only
`nazimSummary`.

So after the caching change, a Rudad filed by a Circle In-Charge was invisible
to the Nazim for up to three minutes **with no way to force it** — pulling
down did nothing. Before caching, leaving the screen and returning refetched
it by accident.

Fixed both ends: the submit path now invalidates it, and the dashboard's
refresh gesture invalidates everything the screen shows.

`myAttendanceCount` is left cached: attendance is marked by an In-Charge, not
by the member reading it, so a three-minute delay is not a lie about something
they just did.

---

## 6 · Nine providers nothing watches — MEDIUM

**Severity:** MEDIUM · **Confidence:** HIGH, zero references outside their own
definitions

`isAuthenticated`, `isAwaitingProfile`, `bazmById`, `bazmCount`,
`financeNotifier`, `circleLeaderboard`, `circlePrayerSupport`, `openTasks`,
`callbackRequests`.

`bazmCount` is the notable one: it exists to gate a Bazm ranking behind "two or
more Bazms", which is exactly the rule the owner described — and the board it
was built for was never made, so nothing calls it.

Some of these were already `bugv2.md` CORE-05 and CORE-06a.

---

## 7 · Two functions answer `anon` — LOW

**Severity:** LOW · **Confidence:** HIGH, called as `anon` and observed

Twenty-five `SECURITY DEFINER` functions are executable by `anon`. Thirteen are
trigger functions and **inert** — probed directly, Postgres refuses with
`trigger functions can only be called as triggers (0A000)`. Ten more are
`is_*` / `my_*` predicates that key on `auth.uid()` and return false or null.

Two return real values to `anon`:

- `program_marked_count(uuid)` → returned `4`. Needs a programme UUID, and
  `anon` cannot list `programs` (SELECT is denied), so it is gated behind an
  identifier obtained elsewhere.
- `month_is_closed(int,int)` → returned `false`. Leaks whether a month is
  closed; not personal data.

Neither is exploitable on its own. Rated LOW deliberately rather than talked
up: the grants are untidy, not open.

---

## Carried forward, unchanged

- `ios/Runner/adhan_full.mp3` is still the 180-second file, so the adhan stays
  guarded off on iOS. Android now has the looping 10-second cut.
- `push_service.dart` has no tap handler — no `onMessageOpenedApp`, no
  `getInitialMessage` — so no notification deep-links anywhere, including the
  year-in-review it was designed around.
- `bugv2.md`'s remaining HIGH findings, deferred by the owner.
- The dashboard's `supabase_admin` default-privilege gap (patch 144 §2): a
  table created from the Supabase dashboard still arrives with `anon`
  TRUNCATE. Not fixable from SQL.

---

# Update — 2026-09-06, later

## 1, 2 and 3 are resolved

Seven dummy accounts now exist on `@muqaddim.internal`, six of them created
through the Admin API and given their role by `set_member_rank` then
`assign_role` — the only path the database permits. The circle dummy was
pointed at `dora`, which had no In-Charge and no members, because
**`assign_role` TRANSFERS**: aiming it at any other circle would have demoted
that circle's real In-Charge.

`.env.local` was rewritten to the strict `TEST_<ROLE>_` shape. Seven stale
free-form lines were commented out rather than deleted — they were binding
`account('member')` to a nonexistent address and shadowing the new entries.

The integration suite went from **1 test running** to **25 passing, 8
skipped**. Every remaining skip wants a Nazim login (see below).

## 8 · Circle and pocket programmes could not be logged at all — HIGH · FIXED

**Severity:** HIGH · **Confidence:** HIGH, proven by inserting the app's exact
row shapes against the live database · **Status:** fixed

The unblocked suite immediately found something the scan itself had missed.
Patch 129 added `programs.scope` with a DEFAULT of `'org'` and the constraint
`programs_scope_matches_ids`, which forbids `'org'` alongside a `circle_id` or
a `pocket_id`. Neither app-side row builder ever set the column:

```
REFUSED   circle_programs_screen row (circle_id)  23514
REFUSED   pocket_ic_provider row  (pocket_id)     23514
ACCEPTED  nazim_programs_screen row (neither)
```

So a Circle In-Charge and a Pocket In-Charge could not log a programme at all,
and had not been able to since 129 shipped. Only the Nazim's organisation-wide
programme — the one case with no ids — still worked.

⚠️ **This is the third instance of the same defect class**: built at both ends,
connected at neither. The column was added, backfilled, constrained, policed
and tested in SQL; the two places that write the table were never told. Every
Dart-side signal was green throughout — clean analyze, 807 passing tests —
because the broken contract lives in Postgres.

Fixed in both builders, with a repository-reading guard test that fails if the
column is dropped again.

## The last skip: there is no test Nazim

Eight tests still skip, all of them wanting a `nazim` account.

`assign_role` refuses `'nazim'` and `set_member_rank` accepts only
`'roofka'`/`'member'` — **the database has no path to appoint a Nazim**, by
design. Creating a dummy one means writing the role directly, past the
privilege trigger, producing a SECOND account with total organisational
control and a recorded password.

Not done here. It is a real security decision and it is the owner's to make.
The alternatives are to reset the real Nazim's password (which locks out a
live person) or to leave those eight checks skipping.

---

# Update — 2026-09-06, final pass

The seven dummy accounts were used as real access points: signed in, walked
through every tab, and looked at. That found four defects nothing else could
have, because each one needs a rendered screen with real data behind it.

## 9 · The achievement banner shipped underlined in yellow — HIGH · FIXED

`RoleShell` mounts its overlays as siblings of the Scaffold in a `Stack`, so
they sit outside the only `Material` in the tree, and a `Text` with no Material
ancestor inherits Flutter's unstyled-text fallback — `TextDecoration.underline`,
double, in yellow. The banner's styles set a colour and inherited the rest, so
the colour looked right and the underline came with it.

⚠️ Nothing could have caught it. A missing Material is a rendering DEFAULT, not
an error: no exception, no overflow stripe, no red test. `OfflineBanner` and
`NudgeBanner` each wrapped themselves in one and were fine, which is exactly
why the two that did not went unnoticed.

## 10 · An empty month drew a bar that was entirely red — HIGH · FIXED

Finance showed "Net this month · PKR 0" over a full red flow bar. The inflow's
share was `span <= 0 ? 0.0 : ...`, so with nothing in and nothing out the
OUTFLOW segment weighed `1 - 0 = 1` and took the whole width. A hairline
"empty" segment existed for that case and never showed — flex 1 against 1000.

This is what a new organisation sees the first time it opens Finance, and what
THIS organisation showed: every figure in the project is still zero.

## 11 · Two FABs, one hero tag — HIGH · FIXED · a regression of the restructure

Opening the leaderboard from Library's More threw *"multiple heroes that share
the same tag within a subtree"*. `StatefulShellRoute.indexedStack` keeps every
branch MOUNTED — that is what makes a tab switch an index change — so all of a
role's tab screens now exist at once, and every `FloatingActionButton` defaults
to the same hero tag. Before the restructure only one tab screen existed at a
time and it could never collide.

⚠️ Nothing in that diff mentioned heroes. It needs two FABs alive plus a push
over them to appear, so only a walk through a real role's tabs finds it.

## 12 · The board overstated where people stood — MEDIUM · FIXED

The members board said "Leading the organisation" to everyone. It scopes to the
caller's circle when they have one (patch 139), and the comment ten lines above
the label says so; the label never followed. A member topping their own circle
of five was told they led the organisation.

## 13 · The podium could not be drawn — MEDIUM · FIXED (patch 150)

Every board ranked with `RANK()`, so ties shared a position and the podium
rendered `2 · 1 · 2` with the bronze plinth labelled 2. Meanwhile
`award_member_medals` already used `ROW_NUMBER`, so it handed bronze to
somebody the board called joint-second.

Owner's ruling: strict unique placement, ties broken by score → consistency →
entity id. Patch 150 applies it to all three boards and to the medals, and
rewrites the standings already stored under `RANK`.

## Where the leaderboard now stands

Asked for explicitly, and checked three ways:

- `isRouteAllowed` admits all seven roles to `/leaderboard` (router_guard_test)
- the More tile leads the shared block on all seven More screens
- the walkthrough WALKS it — More, scroll, tap — for every role whose nav has
  no Leaderboard tab, and asserts all three boards are present

The screen has no role gating in it at all, so a Finance Rufqa opening it sees
what the Nazim's tab shows.

## The laurels were slow, not missing

The three wreaths are Lotties pinned to their last frame, and `Lottie.asset`
paints NOTHING until the JSON parses — no placeholder, no fallback. With no
motion to notice, a parse that lost the race to the first paint simply showed a
podium that never had wreaths. `warmLottie` now runs on mount, overlapping the
parse with the standings query.

## Still open, unchanged

- `ios/Runner/adhan_full.mp3` is still the 180-second file, so the adhan stays
  guarded off on iOS. Android has the looping 10-second cut.
- `push_service.dart` has no tap handler, so no notification deep-links —
  including the year-in-review the feature was designed around.
- `bugv2.md`'s remaining HIGH findings, deferred by the owner.
- The dashboard's `supabase_admin` default-privilege gap (patch 144 §2).
- Nine providers nothing watches (§6 above).
