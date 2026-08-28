# Muqaddim — handover

Flutter + Supabase + Riverpod + GoRouter. Org app for Islami Jamiyat Talaba.
State as of **2026-08-28**, end of the walls / prayer / honours / performance session.

`flutter analyze` clean · **471 tests green** · **schema current through `102`** ·
git initialised and pushed to the owner's GitHub.

> Your memory files carry the durable rules. This file is the session state
> that is not in them, and **what to do next**.

---

## 0. START HERE

### Do this first, before touching anything

```bash
flutter analyze && flutter test --exclude-tags preview
```

Both must be clean. If not, something is wrong before you started.

### The single most important thing to understand

**Four bugs reached the owner's device this session. Every one of them was the
SQL and the Dart disagreeing, and NOT ONE was catchable by `flutter analyze` or
the test suite.**

| Bug | Cause |
|---|---|
| Every wall showed "That did not load" | `PGRST201` — bare `profiles(...)` embed became ambiguous when `wall_post_responses` added a second path |
| An approved member was locked on `/waiting` forever | `approve()` never set `profiles.circle_id`, and *could not* — clients are granted 3 columns |
| Prayer ticks failed with `42501` | Dart used `.upsert()` (needs UPDATE); the SQL deliberately revoked UPDATE |
| No file upload worked at all | `dart:io File` is a stub on web; it compiles and throws at runtime |

**The test suite is entirely offline.** It tests models, guards, layout and
arithmetic. It never makes a Supabase call, so this whole class is invisible to
it. **The highest-value non-feature work left is a small integration suite that
hits the real project as a test user and exercises one write per table.**

Until that exists: after any change touching a query, a policy or a grant,
**assume it is broken until the owner runs it.**

### Platform

**Android and iOS are the target.** The owner tests in Chrome only because
their Android emulator is broken. Web-only failures are acceptable and should
NOT be chased — `csv_export.dart` and `finance_report.dart` still use
`dart:io` and will fail on web. That is fine and the owner has said so.

Uploads take bytes because the web has no alternative. The ONE exception is the
book PDF, which streams from disk on mobile (`kIsWeb` decides) — the floor here
is the cheapest Android on the market, and pulling a 40MB scanned book into RAM
is an out-of-memory kill rather than a slow moment. **Keep it that way.** Images
are capped at 1600px and stay on the bytes path.

---

## 1. WHAT TO DO NEXT

The owner's plan, in their words: go through the app **department by
department** — optimise each, then move on. Nazim is done.

| # | Department | State |
|---|---|---|
| 1 | **Nazim** | ✅ Done this session |
| 2 | **Circle In-Charge** | Next |
| 3 | **Pocket In-Charge** | `pocket_ic_provider` has 5 serial `await ref.watch` — the most of any file |
| 4 | **Bazm In-Charge** | |
| 5 | **Finance** | `finance_attention_provider` has 4 serial awaits |
| 6 | **Library** | `booksNotifier` loads the whole catalogue unbounded |
| 7 | **Member** | Mostly done — dashboard and Honours rebuilt this session |

### What "optimise a department" means here

The owner's rule: **"anything that belongs to the database should be in the
database, not forced into the front end."** Concretely, look for:

1. **Serial `await ref.watch(x.future)` chains** — each is a round trip, and
   they run one after another. `grep -c "await ref.watch"` per provider file.
2. **Whole tables downloaded to compute one number** — the pattern that caused
   the lag. Replace with a `SECURITY INVOKER` RPC returning one row.
3. **Whole lists downloaded to find one row** — `.where(...).firstOrNull` over
   a full-list provider. Replace with a targeted query.
4. **Unbounded ledger reads** — anything without `.limit()`, `.range()` or a
   period filter on a table that grows forever. **PostgREST truncates at 1000
   silently**, so this fails by quietly losing the oldest rows.
5. **Unfiltered `refreshOnChange`** — wakes every device on any row change.

⚠️ **Summary RPCs must be `SECURITY INVOKER`, never `DEFINER`.** A definer
reports the whole organisation's numbers to whoever calls it. As invokers the
counts run under the caller's own RLS and stay scoped by policies that already
exist. `102 §4` has a check that fails if this is ever got wrong.

### Also open

| | |
|---|---|
| **Integration tests** | See §0 and §1a. **The biggest gap in the project, and the owner has agreed to it.** |
| **Reflection prompt** | Designed, not built. One question at a milestone — see the artifact in §6. The piece that makes Honours about character rather than score. |
| **Deepening register** | `achievements.phase` exists and is populated; nothing reads it yet. Wording should graduate with the member. |
| **Fun badges** | Owner wants humour in phase one. Agreed shape: funny about the person's own behaviour ("Thumbs of Fury" — five prayers in ten seconds), not dated meme references. **A spelling-mistake badge is impossible — members generate almost no free text.** |
| **More-tab duplicates** | `pocket_more_screen` and `bazm_more_screen` link to "Add member" forms that already have a FAB on their own tab. |
| **Dark mode** | ~45 bare `AppTextStyles.*` bake navy; ~63 sites pass light-only colour constants. Mechanical. |
| **A manual** | Owner wants a presentable document covering the whole app, for showing others. **After** the app is finished. |

---

## 1a. THE INTEGRATION SUITE — agreed, not yet built

**Do this before more features.** It is the difference between "the code
compiles" and "the app works", and right now only the owner's thumb covers that
gap.

### What it is

Tests that run under `flutter test` like everything else, except they connect
to the **real Supabase project** as a test user and perform **one write per
table**. Not a rewrite of the existing suite — an addition beside it.

⚠️ **It is NOT more manual testing by the owner.** They misread it that way
once and agreed anyway; do not let them think they are being handed work. The
only thing needed from them is a throwaway account.

### What to ask the owner for

- A **throwaway test account** — known email and password, a member with no
  real data, in a real circle.
- Ideally a second one holding **Circle In-Charge**, so both sides of approve /
  post / mark can be exercised.

Put the credentials in `.env.local` (already gitignored — verified) and read
them the way `supabase_config.dart` reads its keys. **Never commit them.**

### What it must cover, and why these

Every one of these is a bug that actually shipped this session:

| Test | Would have caught |
|---|---|
| Load each of the four walls | `PGRST201` — the ambiguous embed |
| Approve a join request, then read the member's `circle_id` | the lockout |
| Tick a prayer, then untick it | the `42501` upsert |
| Upload an avatar and a wall image | the `dart:io` stub |
| Call every summary RPC | a definer/invoker mistake, a renamed column |
| Insert a programme, mark attendance, read `attendance` back | the derived-total triggers |

Tag them (`@Tags(['integration'])`) so `flutter test --exclude-tags preview`
stays fast and offline, and they run deliberately.

### The rule that makes it worth having

**Any change touching a query, a policy or a grant gets a test here in the same
commit.** Four bugs, one shape — the SQL and the Dart disagreeing — and the
existing suite cannot see any of it because it never makes a network call.

---

## 2. THIS SESSION — DO NOT REDO

### Walls are the In-Charge's noticeboard (`99u`, `99v`, `99x`)

- `wall_insert` narrowed: pocket walls are IC-only (they let any member post).
- `mayPostToWall()` in `wall_actions.dart` mirrors the policy and gates every
  compose FAB. **One predicate, four screens.**
- **Canned replies are the ENTIRE reply mechanism** — no free text, ever. Five
  answers: `yes`, `late`, `maybe`, `no`, `call_me`. Free text would have meant
  threads, per-reply notifications, and a moderation story.
- `call_me` gets its own view (`wall_callback_requests`) with the phone number
  attached — it is a task, not a headcount.
- Nazim wall added (`wall_type = 'org'`), **Roufka and In-Charges only**.

### Attendance is derived (`99v`)

`attendance = marked records + guest_count`, forced by triggers. **Never write
`programs.attendance`** — a BEFORE trigger overwrites whatever is sent.

- Marking was POCKETS ONLY; circles typed a headcount with nobody named.
  `programRosterProvider` now follows the programme's scope.
- Org-wide programmes are possible (both scope ids NULL) and the Nazim has a
  screen for them.
- RSVPs pre-tick the roster **only when nothing has been marked yet** — a
  promise must never overwrite a record. `yes` and `late` both pre-tick.

### Prayer check-in (`99z`) — the daily habit

On **every** role's dashboard. Everything else in this app moves weekly.

⚠️ **PRIVACY, and read this before touching any policy on `prayer_log`:**
- Exactly ONE `SELECT` policy — own rows. No In-Charge policy. No Nazim policy.
- The In-Charge's pastoral view is `circle_prayer_support()`, an **aggregate**:
  days logged and a last date, never which prayer on which day.
- `99z §6` FAILS if a second SELECT policy appears or the function starts
  returning rows.
- **Never put prayer on a leaderboard.** It is self-reported; the moment it is
  competitive, lying to it has a payoff.

Tone rules, which are the feature: no row ever means "missed"; today never
breaks a streak; nothing counts what is undone (no "2 of 5", no red).

### Honours (`101`) — three tiers, deliberately unalike

`Badges` was renamed throughout. **Standing** (conferred — plaque with the
header gradient, no progress), **Earned** (grouped by track, ONE next rung
shown), **Belonging** (quiet chips, earned-only).

- **Aanat badges removed on the owner's call**: finance is a tax collector, and
  contributing is an obligation, not an accomplishment. They were also
  unawardable — `finance_members` has no link to `profiles`.
- `101 §4` has a check listing **any badge no award routine can grant.**

### Performance (`102`)

**This was the lag.** `nazimSummary` awaited seven providers in series, each a
whole table, to produce seven integers. Now one RPC. Same for circle and
pocket. Also fixed: `my_prayer_streak()` (was one index scan per day),
`currentMonthRudad` (every Rudad ever filed), `roofkaList` (O(n·m) scan in
Dart), two unfiltered wall subscriptions, `pocket_detail_screen` (downloaded
every profile to find one In-Charge).

### The waiting screen and two live trapdoors

- `dashboardFor` sends unplaced members to `/waiting`, now a real screen with
  the same four bands as every dashboard.
- ⚠️ **`/onboarding/circle` was a DEAD LINK for every signed-in user** — the
  whole `/onboarding` prefix counted as an auth route.
- ⚠️ **Your own profile lived at `/member/profile`**, so the guard refused it
  to every non-member role. It is `/profile` and shared now.

---

## 3. TRAPS — hard-won, do not rediscover

### PostgREST embeds break when a THIRD table joins two you were embedding
`profiles(...)` on `wall_posts` was fine until `wall_post_responses` added FKs
to both. PostgREST then sees two paths and **fails the whole query** with
`PGRST201`. Always hint: `profiles!wall_posts_posted_by_fkey(...)`.
Same trap already documented for `expenses`, `tasks`, `circle_join_requests`,
`pocket_to_circle_requests`.

### `SECURITY DEFINER` does NOT exempt you from a trigger
`guard_profile_privileges()` blocks nine columns on `profiles` unless
`muqaddim.privileged_op` is `'on'`. `99w` failed with `P0001` because of this.
Postgres's hint says to grant the privilege — **that hint is usually wrong.**

### `.upsert()` needs UPDATE; `.upsert(ignoreDuplicates: true)` does not
The second compiles to `ON CONFLICT DO NOTHING`. Use it on append-only tables.

### `dart:io` COMPILES on web and throws at runtime
Not a build error. Every upload takes bytes now (`XFile.readAsBytes()`).

### PostgREST truncates at 1000 rows SILENTLY
Any unbounded select on a growing table loses its oldest rows with no error.

### A verification block that says FAIL must be READ
`99d`'s check reported FAIL from the day it was written — an In-Charge could
award themselves any badge — and nobody looked. **Twice now.** Read every
`status` column after every patch.

### Column-list `GRANT`s are REPLACED, not merged
`GRANT UPDATE (a, b)` wipes a previous `GRANT UPDATE (c)`. Replaying `99`,
`99g` or `00b` silently drops `avatar_url` and reopens the badge-write hole.

### `ref.watch` inside `ListView.builder` subscribes the whole screen
Use a `Consumer` so the rebuild scopes to one row.

### Other standing traps
- A childless `ColoredBox` in a `Row` collapses to zero height — use
  `CrossAxisAlignment.stretch`.
- `AppTextStyles.*` bake light-mode colours — always
  `.copyWith(color: context.textPrimary)`.
- `context.hairline` as a progress track reads as FULL in dark — use
  `context.insetSurface`.
- **Use the Edit tool, not `perl -pi` or heredocs**, for anything containing
  `${...}` or backticks. Mangled silently four times this session.
- This org's ordinary month is SEVEN DIGITS — layout-test money at 320dp × 1.6.

---

## 4. SQL PATCH ORDER

`00 → 99 → 99a → 99b → 99d…99t → 99u → 99v → 99w → 99x → 99y → 99z → 100 → 101 → 102`

(no `99c`; Storage policies live in `99i`)

**Everything through `102` is applied.** `diagnose_wall.sql` is a diagnostic,
not a patch — do not run it as one.

⚠️ After ANY patch, read every `status` column. `99v §2` and `99w §3` REWRITE
EXISTING DATA.

---

## 5. OWNER'S BRIEF

> Elegant, minimal, a wow effect. Moderately Islamic — not over the top.
> Premium enough that someone thinks "five to ten thousand dollars". No random
> designs — one system everywhere.

> "The database is rich and the UI is even richer, with the UX being so simple
> that nothing is overlooked."

Stated this session:

- **The front end should be richer than the back end**, and the join between
  them as smooth as possible.
- The app should become **part of someone's life** — so integrated they use it
  without thinking.
- Priorities named: **runnable, scalable, reliable, trustworthy, graceful.**
- Small quality-of-life actions belong in **sheets and popups**, not new tabs
  and screens. There are too many screens for small things.
- **More tabs should not restate what their own screen already does.**

`design_ref_11.jpg` (IQRA) is the structural ancestor: every dashboard is four
bands — **header → progress → cockpit → activity**. `design_refs/light mode.jpg`
and `dark mode.jpg` are the palette authority and match `theme.dart` exactly.

**Any frontend change must go through `/impeccable:impeccable`** — the owner
asked for this explicitly. Chart work loads `dataviz` first.
**Do not touch the backend** beyond the SQL files.

---

## 6. THE HONOURS DESIGN

The owner's model, agreed in detail. Full write-up:
**https://claude.ai/code/artifact/8c3fd8b3-6b22-4834-a3fe-65a42273f387**

Three phases, each with a **different job** — not three volumes of one voice:

| Phase | Job | Example |
|---|---|---|
| Engagement | come back tomorrow | *Early Riser* — Fajr, three days running |
| Knowledge | teach something | *Forty Fajrs* — the badge carries the lesson |
| Character | name who they became | *The Standing Hour* — a year of Fajr |

**Putting the teaching inside the reward is what stops it being a lecture.**
Nobody opens an app to be taught; everybody opens one to collect what they
earned.

⚠️ **Phases advance on days the member SHOWED UP, never on the calendar.**
Someone absent three months is a beginner again.

Also agreed: mercy in the streak (a gap pauses, it does not punish — but bound
it, or the number becomes a lie); show ONE next rung, never a wall of forty;
badge the habit, never the quantity, wherever quantity reveals something
private.

The audit from earlier in the session:
**https://claude.ai/code/artifact/8c680d85-0fa0-4133-9238-ff429e2bc4c4**

---

## 7. HOW THE OWNER WORKS

- Speaks by voice, so transcription garbles names — "Roofka/roufcar" is
  **Roufka**, "NASA/Nazum" is **Nazim**, "Aianet" is **Aanat**.
- **Tests on the real device constantly** and reports what breaks. Take those
  reports seriously: four real bugs came from them this session and none were
  visible in the code.
- Wants opinions, not compliance. Has overruled recommendations (prayer
  visibility) and improved proposals (the three phases were their refinement of
  a weaker idea). **Say what you think, then build what they decide.**
- **Do not claim something works when it has not been verified on device.**
  Two wrong diagnoses were guesses stated too confidently. If you do not know,
  say so and get the error text.

---

## 8. A NOTE TO WHOEVER PICKS THIS UP

Written at the end of a long session, by the agent who did the work above. Not
facts — those are in §0–§7. This is the judgement that does not survive in a
diff.

**Read the verification blocks. Actually read them.** Two separate patches sat
there reporting `FAIL` for weeks — `99q` in an earlier session, `99d` in this
one — and both were skipped because everything *looked* fine. `99d`'s meant any
In-Charge could award themselves any badge. The checks in these files are
unusually good. They are worth nothing if you scroll past the output.

**I was wrong twice, out loud, and both times it cost a round trip.** I decided
the wall was broken by a Riverpod misuse, and later that avatars were broken by
a missing bucket. Neither was true. What ended it both times was the actual
error string from the actual device. When you do not know, say you do not know
and go get the message — the owner will send it, and it takes minutes instead
of an afternoon.

**The thing that keeps going wrong here is reach, not capability.** Over and
over: a feature built properly at both ends with nothing connecting them. Wall
delete shipped for months with no button. Notifications were written for every
member and displayed to nobody. Attendance marking existed for one scope out of
four. Ceremonial titles work and could not be given to a Roufka. When you add
something, the last question is not "does it work" — it is **"can anyone get to
it."**

**Do not let the database and the client drift.** They are two descriptions of
the same rules, and every real bug this session lived in the gap between them.
`mayPostToWall()` exists to mirror `wall_insert`; keep that pattern when you add
anything similar, and put a check in the SQL that fails if they diverge.

**The comments in this codebase carry reasoning, not description.** They say
*why* a thing is the way it is and what happened when it was otherwise. That is
deliberate and it has paid for itself repeatedly — half of what I fixed, I
fixed because a previous comment told me where the body was buried. Match that
standard. A comment restating the code is worse than none.

**Resist tidying the SQL.** Those files are append-only history: `99u`
deliberately repeats clauses from `99d`, `100` exists only to undo something
`99` created. It reads as redundant and is not. A `DROP POLICY ... CREATE
POLICY` replaces the *whole* expression, so anything you leave out is revoked
rather than inherited.

**On the owner.** They speak by voice, so the transcripts mangle names and
sometimes the sense — read for intent. They test on a real device constantly
and their reports are the most valuable signal in this project. They want your
opinion and will argue with it: they overruled me on prayer visibility and were
entitled to; they also improved my three-tier badge design into something
better than what I proposed. **Say what you think plainly, then build what they
decide.** They notice the difference between agreement and thought.

**What this app is actually for.** It is not an org tool with an Islamic theme.
The owner's aim is that it becomes part of someone's day — that a member opens
it and, over a year, is a slightly better version of themselves for having done
so. The prayer check-in and the Honours ladder are the only parts that touch
that directly, and they are the parts most easily ruined by treating them as
engagement mechanics. Guard the tone: nothing counts what was missed, nothing
competitive that should be private, and no badge that a person would be
embarrassed to have cared about.

The database is the strongest thing here. The design system is real. What is
left is mostly reach and polish. It is closer to done than it looks.

Good luck.
