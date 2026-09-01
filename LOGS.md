# Muqaddim — logs

Flutter + Supabase + Riverpod + GoRouter. Org app for Islami Jamiyat Talaba.
State as of **2026-08-29**, end of the audit / universal-library / packaging
session.

`flutter analyze` clean · **539 offline tests green + 31 live** · **schema applied and verified through `108`** · **release APK builds** ·
git initialised and pushed to the owner's GitHub.

> Your memory files carry the durable rules. This file is the session state
> that is not in them, and **what to do next**.

---

## 0. START HERE

### Do this first, before touching anything

```bash
flutter analyze && flutter test --exclude-tags "preview || integration"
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

**The OFFLINE suite is blind to all of it.** It tests models, guards, layout
and arithmetic and never makes a Supabase call.

**That gap is now closed — see §1a.** `flutter test --tags integration` runs 31
checks against the real project as seven roles, and it found three more bugs of
this exact class on its first run. After any change touching a query, a policy
or a grant: **add a check there in the same commit, and run it.**

### Platform

**Android and iOS are the ONLY targets — the owner restated this.** Web is not
one. Do not spend anything chasing a web-only failure.

`csv_export.dart` and `finance_report.dart` no longer touch `dart:io` at all;
they hand `share_plus` bytes via `XFile.fromData`, which is what Android and
iOS want anyway. `lib/core/storage.dart` is the only remaining `dart:io`, and
its mobile branch must stay.

Uploads take bytes because the web has no alternative. The ONE exception is the
book PDF, which streams from disk on mobile (`kIsWeb` decides) — the floor here
is the cheapest Android on the market, and pulling a 40MB scanned book into RAM
is an out-of-memory kill rather than a slow moment. **Keep it that way.** Images
are capped at 1600px and stay on the bytes path.

---

## 0a. WHAT THE LAST SESSION DID — AND WHAT IT LEFT

### ⚠️ RUN THIS FIRST

**`103` … `108` are ALL applied and verified live.** Nothing is outstanding.

Verified after the fact, not assumed: `circle_leaderboard` returns
`rank_position`, and unambiguous roster drift is **0**.

`107` matters more than its size suggests. The repo's SQL and the live database
had **drifted**: `99d` declares `circle_leaderboard() RETURNS TABLE (position
INT, …)` while the deployed function returns `rank_position`. Somebody renamed
it in the dashboard and never updated the patch — almost certainly because
`position` is a reserved SQL word. **Replaying `99d` as written would silently
break the member leaderboard again.** `107` makes the file agree with the
database.

**`108_move_the_roster_row_too.sql`** — `assign_role()` updates `profiles` and
never touches `org_members`, so moving somebody between circles leaves their
roster row behind. The old circle still lists them, the new one does not, and
attendance, streaks and `rank_counts()` all follow the roster — so they are
counted into the WRONG circle's Rudad. Live proof: `roofka2` is Circle
In-Charge of makki with a roster row still in jama.

⚠️ `108` §3.2a lists profiles carrying BOTH a circle and a pocket. It does NOT
move them: correct for a Pocket In-Charge, a leftover for anyone else, and the
difference is a judgement call. They exist because `assign_role()` writes
`COALESCE(p_pocket_id, pocket_id)` — **a scope can never be cleared once set.**

`supabase/seed_library_demo.sql` is a **seed, not a patch** — do not put it in
the patch order. Undo is `DELETE FROM books WHERE description LIKE '[demo]%'`.

### Bugs found and fixed — code verified, DEVICE verification still owed

| Bug | Class |
|---|---|
| Members could not save an RSVP on any wall | `.upsert()` against a column-restricted UPDATE grant |
| The Bazm pocket **Wall tab** had been dead for weeks | `PGRST201` — an unhinted `profiles(...)` embed the walls fix missed |
| **All Urdu text in the app rendered as empty boxes** | no `fontFamilyFallback` — Poppins and Inter carry no Arabic glyphs |
| Pocket attendance wrote `programs.attendance` by hand | the write outlived `99v`, which made it derived |
| Circle pockets pulled every pocket in the organisation | filtered in Dart instead of Postgres |
| `programs.forCircle` / `forPocket` unbounded | `build()` was bounded and pointed at two queries that were not |
| Finance dashboard opened on a chain of seven serial round trips | `financeAttention` awaited `preCloseChecks`, itself four serial |

### Two that looked like data loss and were neither

| Reported as | Actually |
|---|---|
| "achievements aren't being saved — I saw it three times" | They were saved the whole time. `seen_achievements` was **one device-wide Hive key with no user scoping**, and sign-out does not clear it. Switching accounts overwrote each other's set, so every return looked fresh. Now `seen_achievements_<uid>`. ⚠️ The other direction is worse and would never have been noticed: two people on one device holding the SAME badge meant the second person's celebration was **swallowed**. |
| "the name a person types isn't carried over — they get 'New User'" | `OnboardingNotifier` was `@riverpod`, which is **auto-dispose**. Every use is `ref.read`, so nothing ever watches it — the provider was created for the read and thrown away, and `setName` wrote into an object that no longer existed. Signup metadata went up empty, `handle_new_user()` hit its NOT NULL handler, and inserted "New User". One line: `@Riverpod(keepAlive: true)`. |

⚠️ **The obvious test for the second one passed against the broken code.** In a
`ProviderContainer` an auto-dispose provider is not collected synchronously, so
reading it back in the same test still finds the value. The real check reads
the GENERATED provider type and fails if `AutoDispose` reappears. Twice this
session a first-draft test could not fail; check yours can.

### The three that only a live call could find

All three read a key the function does not return. A missing key is null, the
provider coerces null to 0, and the screen shows a **confident wrong number** —
no exception, no empty state, nothing in the log.

| RPC | returns | the Dart read | what it cost |
|---|---|---|---|
| `monthly_report_full` | `total_aanat`, `total_fund`, `total_zaati_*`, `markaz_submitted` | `aanat`, `fund`, `zaati_*`, `markaz` | the statement would have printed **zero Aanat, Fund, Zaati and Markaz** on a permanent financial record |
| `bazm_dashboard_summary` | `pending_count`, `pending_total` | `pending_expense_*` | the Bazm dashboard reported **no pocket expenses awaiting review, ever** — rule 19 is that role's whole job |
| `circle_leaderboard` | `rank_position` | `position` | **every row on the member leaderboard ranked 0** |

`monthly_report_full` also returns its three breakdowns as **arrays**
(`json_agg`), and all three were cast to `Map` — that one crashed outright,
and the crash was the only thing preventing the wrong figures from printing.

⚠️ **`leaderboard_test.dart` was GREEN the whole time.** Its fixture was
written from what the Dart expected rather than what the database sends, so it
agreed with the bug and pinned it in place. That is why the checks below read
the SQL and the database rather than restating either.

### Checks that now run on every `flutter test`

- **`test/providers/embed_ambiguity_test.dart`** reads the real foreign keys
  out of the real schema and fails on any unhinted embed with two paths. It
  found the Bazm wall bug. ⚠️ **It will fail the moment `book_downloads`
  lands** (phase 2 of BUILD_17) — that table is a composite-PK junction
  between `books` and `profiles`, exactly like `wall_post_responses`. Expect
  it; do not work around it.
- **`test/providers/wall_rsvp_test.dart`** parses the `CHECK` constraint out
  of `99x` and fails if the Dart `RsvpAnswer` values drift from it.
- **`test/providers/rpc_shape_test.dart`** reads each summary function's
  declared output columns out of the patches and fails if a provider reads a
  key the function does not return. It catches all three bugs above.
  ⚠️ It takes the **last** definition in **patch order** — these files are
  append-only history, so `107` supersedes `99d`, and a check that reads the
  first definition is reading history rather than the schema.
- **`test/providers/monthly_report_test.dart`** does the same for
  `monthly_report_full`, plus the array-vs-map shape.

### The static audit is finished. These came back CLEAN

Restricted-privilege writes (11 tables, column by column) · ambiguous embeds
(all 20 embed shapes against the FK graph) · RPC existence (31) · RPC argument
names (37 call sites — PostgREST matches by name, so a rename fails silently) ·
column-name drift (every Dart filter column exists in the schema).

### Still open, and NOT blocked on anything

Three unbounded ledger reads, all in `paged.dart`'s own list of tables that
must be bounded:

| | |
|---|---|
| `tasks_provider.dart:29` | no limit, no period filter. Completed tasks grow forever. |
| `library_provider.dart:182` | `book_loans`, filtered by `is_returned` only |
| `notifications_provider.dart:79` | unread-only, so self-limiting — lowest risk of the three |

⚠️ **Do not "fix" these with a bare `.limit()` without checking what consumes
them.** `causeEntries` in `collection_provider.dart` is deliberately unbounded
and carries a comment saying so: the same list feeds a CSV export, and fifty
rows exported instead of two hundred is a wrong financial record handed over
as a right one. A visible short list is a bug; a short export is a lie.

---

## 0b. SHIPPING TO A DEVICE

```bash
flutter build apk --split-per-abi
```

`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` — **~29 MB**, and the
one to install on any modern phone. `--split-per-abi` matters: the universal
APK is **74 MB**, because it carries native code for arm64, armeabi-v7a and
x86_64 at once. The assets are only ~6 MB of that.

WhatsApp refuses the `.apk` extension. Rename to `.apk.txt` and back, or use
Drive. The phone needs "Install unknown apps" for whatever opens it.

⚠️ **Still signed with the Flutter template's DEBUG keys**
(`android/app/build.gradle.kts`). Fine for sideloading; not for distribution,
and a differently-signed build will not install over it.

### ⚠️ THE ANDROID BUILD WAS BROKEN THE WHOLE TIME, AND NOTHING COULD SEE IT

Nobody had ever run `flutter build apk`. It failed three times, each failure
hiding the next:

| Failure | Cause |
|---|---|
| `Namespace not specified` | AGP 8 requires it; `flutter_qiblah` 2.2.1 predates the requirement |
| `Inconsistent JVM-target … (1.8) and (21)` | the plugin pins neither, so Java and Kotlin defaults diverged |
| `Unresolved reference 'Registrar'` | **the real one** — it uses the **v1 Android embedding, which Flutter has removed** |

The third is unfixable from outside the package: no Gradle setting brings back
a deleted Flutter API. I attempted the build-config route twice before
concluding the dependency had to go — worth knowing so nobody tries again.

**The upgrade cascaded**, because each package pinned the next:

`flutter_qiblah` 2.1 → 3.2 · `geolocator` 10 → 14 · `share_plus` 9 → 10

`flutter analyze` came back clean: the app uses seven `flutter_qiblah` symbols
and exactly two `geolocator` enum values, and `Share.shareXFiles` still exists
on 10.x. **But none of it has run on a device.** Qibla, every CSV export and
the finance PDF all sit on freshly-upgraded ground — try those first.

### Two config gaps that fail SILENTLY

- **Android 11 package visibility.** `AndroidManifest.xml` now declares a
  `<queries>` entry for `VIEW` + `https`. Without it `url_launcher` finds no
  handler and returns **false rather than throwing** — so reading a book PDF,
  downloading one, and opening a filed monthly statement would each report
  "nothing on this device can open that file" on a phone that opens PDFs fine.
- **`android/build.gradle.kts`** supplies a namespace and pins JVM 17 for any
  subproject missing them. Registered inside the FIRST `subprojects` block:
  the `evaluationDependsOn(":app")` block below it forces evaluation, so an
  `afterEvaluate` added after it is rejected outright. And the Java version is
  set on `android.compileOptions`, NOT on the `JavaCompile` tasks — AGP writes
  the task values afterwards and silently overwrites a task-level setting.

### iOS — reviewed, NEVER BUILT

`Info.plist` is correct for what the app does: `NSLocationWhenInUseUsageDescription`
and `NSPhotoLibraryUsageDescription` are present, the picker is
`ImageSource.gallery` only (so no camera key is needed), and only `https` URLs
are launched (so no `LSApplicationQueriesSchemes`). Deployment target 13.0
clears geolocator 14's floor.

⚠️ **That is a config review, not a build.** `flutter build ios` needs macOS
and this was developed on Windows. Android was broken by a dead plugin that no
test could see — **iOS may carry the same thing.** First command on a Mac:

```bash
flutter build ios --no-codesign
```

---

## 1. WHAT TO DO NEXT

**All seven departments are swept.** The owner's plan was to go through the
app department by department, optimising each. That is finished; what follows
is the record of what each pass found.

| # | Department | State |
|---|---|---|
| 1 | **Nazim** | ✅ Done |
| 2 | **Circle In-Charge** | ✅ Done — all five criteria swept |
| 3 | **Pocket In-Charge** | ✅ Swept — 3 whole-list scans replaced by `pocketById`, one chain parallelised |
| 4 | **Bazm In-Charge** | ✅ Swept — the summary read two keys that do not exist |
| 5 | **Finance** | ✅ Swept — two nested serial chains now run in parallel |
| 6 | **Library** | ✅ Swept — clean; see the `books` note in `paged.dart` |
| 7 | **Member** | ✅ Swept — the leaderboard ranked every row 0 |

**Also this session:** the Nazim's members tab now drills into a person.
Tapping a Roufka opened an actions sheet and nothing else, so the Nazim decided
somebody's responsibility with no attendance, streak, titles or programmes on
screen — all of which `MemberDetailScreen` had carried all along and only the
Circle In-Charge's roster reached. `MemberDetailBody` is that screen's body,
extracted so both render one implementation; `orgMemberForProfile` is the
lookup that was missing. ⚠️ A Roufka may have NO roster row — promotion writes
to `profiles` and places nobody — and the screen says so rather than rendering
an empty person.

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
| **Two ambiguous profiles** | `roofka2` and `roofka3` carry a stale `pocket_id` alongside their circle. `108` §3.2a lists them; clearing is a judgement call, not a patch. |
| **Reflection prompt** | Designed, not built. One question at a milestone — see the artifact in §6. The piece that makes Honours about character rather than score. |
| **Deepening register** | `achievements.phase` exists and is populated; nothing reads it yet. Wording should graduate with the member. |
| **Fun badges** | Owner wants humour in phase one. Agreed shape: funny about the person's own behaviour ("Thumbs of Fury" — five prayers in ten seconds), not dated meme references. **A spelling-mistake badge is impossible — members generate almost no free text.** |
| **More-tab duplicates** | `pocket_more_screen` and `bazm_more_screen` link to "Add member" forms that already have a FAB on their own tab. |
| **Dark mode** | ~45 bare `AppTextStyles.*` bake navy; ~63 sites pass light-only colour constants. Mechanical. |
| **A manual** | Owner wants a presentable document covering the whole app, for showing others. **After** the app is finished. |

---
## 1a. THE INTEGRATION SUITE — BUILT, AND IT RUNS

```bash
flutter test --tags integration
```

**31 checks against the real project**, as seven different roles. It exists
because the offline suite makes no network call and therefore cannot see the
one class of bug that has ever reached the owner's device.

### How it protects itself

⚠️ **It writes to the LIVE organisation's data.** Three rules hold it in check
and none is optional:

1. **Read-only wherever a read proves the point.** Shapes and permissions are
   readable; most of the suite never writes at all.
2. **Every write is undone in the same test that made it**, via `addTearDown`.
   Nothing it creates could be mistaken for real — one probe programme, one
   RSVP, one prayer tick, one 1-pixel PNG. No members, no money, no Rudad.
3. **A missing account skips, never fails.** `Session.forRole()` returns null
   when `.env.local` has no such login, and the test marks itself skipped with
   the reason. A fresh clone or CI with no `.env.local` runs nothing.

### ⚠️ `dart_test.yaml` declares the tags and does NOT skip them

An earlier attempt put `skip:` under the tag. A `skip` applies **even when the
tag is asked for by name**, so `--tags integration` skipped the entire suite
and reported success — a test run that cannot fail, which is worse than none.
Safety lives in the code, not in config that cannot be overridden.

This is why the default command is now:

```bash
flutter test --exclude-tags "preview || integration"
```

### What it covers

| Area | What it proves |
|---|---|
| **Shapes** (9) | every summary RPC returns the keys its provider reads — the class that produced three live bugs |
| `monthly_report_full` | the three breakdowns are arrays, not objects |
| **Walls** | the hinted embed works AND the bare one still returns `PGRST201` |
| **RSVP** | answer → change → withdraw, the exact sequence that was refused |
| **Refusals** | a member cannot write a book, post to a wall, or write to `finance-reports` |
| **Privacy** | prayer is own-rows-only; the Nazim gets nothing from `circle_join_requests`; no points column on the leaderboard |
| **Placement** | every approved join request has a placed member — the lockout, asked of the data |
| **Markaz** (`105`) | a Markaz expense is redirected, lands in exactly one table, and returns **zero rows** |
| **Derived totals** (`99v`) | the client sends `attendance: 999`, the database stores the derived figure |

**The refusals matter more than the features.** Every bug that reached the
owner's device was a scoping failure, and a suite that only proved things work
would have passed while none of them did.

### The one gap

The derived-attendance test verifies the `BEFORE` trigger (client sends 999 →
database stores 2) and then **skips** the `AFTER` half, because `pocket jama`
has no members to mark. **Add one member to any pocket the Pocket In-Charge
account runs** and the last check completes itself.

### Accounts

Seven, in the gitignored `.env.local`: nazim, circle IC, pocket IC, bazm IC,
finance, member, and a member in a SECOND circle. The loader accepts the owner's free-form notes
(`nazim account: x@y.com  n.pass:secret`) as well as `TEST_ROLE_EMAIL=` pairs,
and tolerates the spellings already in the file — "finace", "acccunt".

### ⚠️ `isolation_test.dart` IS THE MOST IMPORTANT FILE IN THE SUITE

Everything else asks "can this role do its job", and **every one of those tests
would pass on a database with no row-level security at all.** A wide-open
project sails through them.

`isolation_test.dart` signs in as two plain members of two different circles —
`roofka3` in jama and `anosh` in makki — and checks that neither can see a
single row belonging to the other, across `profiles`, `org_members_view`,
`wall_posts`, `programs`, `circle_join_requests`, `expenses` and
`rudad_reports`. It also asks for the other circle **by id** and expects
nothing back.

Not "cannot edit" — cannot SEE. **RLS filters silently**: a leak does not
throw, the rows simply arrive. That is the failure mode of every bug that has
reached a device, and a second circle is the only thing that can catch it.

It passes today: zero foreign rows on all seven tables, both directions.

### The rule that makes it worth keeping

**Any change touching a query, a policy or a grant gets a check here in the
same commit.** Six bugs this session, one shape — the SQL and the Dart
disagreeing — and the offline suite cannot see any of it.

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

`00 → 99 → 99a → 99b → 99d…99t → 99u → 99v → 99w → 99x → 99y → 99z → 100 → 101 → 102 → 103 → 104 → 105 → 106 → 107`

(no `99c`; Storage policies live in `99i`)

**Applied through `106`. `107` IS WRITTEN AND NOT YET RUN.** `diagnose_wall.sql` is a diagnostic,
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
