# BUG.md — device-test findings, worked systematically

41 items from the owner's first real Android build, 2026-08-29. Detail and
first-read diagnosis for each live in
`muqaddim_spec_documents/BUILD_18_DEVICE_TEST_FINDINGS.md`; this file is the
working tracker. **Numbers are stable — refer to items by them.**

Status: `[ ]` not started · `[~]` in progress · `[x]` fixed, tests green ·
`[D]` fixed and verified on device by the owner · `[?]` blocked on an answer

> ⚠️ **`[x]` IS NOT DONE.** Item 23 was marked fixed last session and is still
> happening on the new build. Only the owner moves something to `[D]`.

### The audit (`A`) backlog — MEASURED 2026-09-02

The 57 unticked `A` items were checked against the code rather than counted.
**Result: 56 are resolved, 1 was a live bug and is now fixed.**

- **A25 was only half done, and the half missing was the important one.**
  Six of the eight write methods in `collection_provider.dart` called
  `_refreshSummaries()`. `logAanat` and `logAanatMonths` — **the branch's main
  collection stream** — did not, so logging Aanat left the balance,
  carry-forward, collection rate and health score showing the figure from
  before the payment until the app was restarted. That is device item 1/6, still
  live. Fixed, and guarded by `test/providers/money_writes_refresh_test.dart`,
  which was watched failing on `logAanat` before being trusted.
- **A42 closes with a better mechanism than it was written with.** Its claim
  that "adding any table that references both ends breaks these" is
  **overstated**: PostgREST only treats a table as a junction when its primary
  key is the composite of the two FKs. `wall_post_responses` is
  `PRIMARY KEY (post_id, user_id)` — a junction. `attendance_records` has a
  surrogate `id`, so `programs → profiles` is unambiguous and always has been.
  `embed_ambiguity_test` already encodes exactly this; a live probe of all
  three remaining bare embeds returned 200.
- **A40 is narrower than written.** The financial period is a required
  parameter chosen by the screen, not derived from the device clock. What
  remains is `collected_on` defaulting to today, which the user can override.
- **A43 stands, at low severity** — four providers capture `DateTime.now()` in
  their body, so an app left open across midnight on the 1st serves last month.
  Needs the app open across a month boundary.
- **A49, A54, A55 were withdrawn or resolved differently** — see
  `SUGGESTIONS_AUDIT.md`. A55 in particular was a counting error: meaning
  already in words beats a `Semantics` wrapper.

Everything else verified fixed in code.

### SQL patches — ALL APPLIED

**2026-08-30 — the owner ran `109` through `114` and reported them clean.**
So every "**needs `1xx` run**" written below now means *applied, and waiting on
device verification* — the patch is live, the behaviour is unseen. Nothing in
this file is still blocked on SQL.

### State of the test suite

`flutter analyze` clean · **629 offline tests green**
(`flutter test --exclude-tags "preview || integration"`).

Two things that look like failures and are not, both found while working:

- **`isolation_test` is SKIPPING, not passing.** The `other` control account
  has been given the **Bazm In-Charge** responsibility, and a Bazm In-Charge
  reviews pocket expenses across the whole organisation — so it legitimately
  sees rows outside its circle. The suite reported that as a cross-circle data
  leak. It now checks its own premise and says so instead. **This is a real
  loss of coverage: the only file that proves a negative is currently not
  running.** Point the `other` role at a plain member with no responsibility in
  `.env.local` to restore it.
- **`design_preview_test` goldens fail on any day but the day they were taken.**
  The whole pixel diff is the Hijri date and the next prayer time. They are
  tagged `preview`, excluded from ordinary runs, and regenerated with
  `flutter test --update-goldens --tags preview` when you want to look.

And one that was real: `rpc_shape_test` assumed LF line endings. With
`core.autocrlf=true` some checked-out files hold CRLF, `\n}\n` matched nothing,
and the scan ran to end-of-file — reporting three healthy RPCs as drifted, in
the exact words a genuine drift would use. Fixed by normalising on read.

---

## ⚠️ RUN THESE TWO SQL PATCHES OR NOTHING BELOW IS FIXED

```
supabase/109_realtime_rosters_and_programs.sql
supabase/110_celebrated_achievements.sql
```

Both are idempotent and both end in verification queries — every `status`
column must read `OK`. Items 1, 6 and 23 are wired in Dart already and will
behave EXACTLY as before until these run, with nothing reporting why.

---

## Order of work

Root causes before symptoms, correctness before design. Several reports share a
cause, so the count of items is not the count of fixes.

### 1 — Systemic, and probably several reports at once

- [x] **1 / 6** Nothing refreshes until the app is restarted. **FIXED in Dart —
      needs `109` run, then device verification.**

      The cause was not the writes. **This app already had a working refresh
      mechanism — `refreshOnChange` in `lib/core/realtime.dart` — and it was
      wired for the WALL ONLY**, because the wall was the one feature that
      asked for it by name. Everything else refreshed only when a writer
      remembered to invalidate it, and the writers call `ref.invalidateSelf()`,
      which refreshes the notifier NO SCREEN WATCHES while the screens read
      sibling providers that were never told. Members had five such providers,
      programmes six.

      So rather than eight hand-maintained invalidation lists — each one wrong
      the moment a ninth provider is added — the providers now watch their own
      table. Smaller diff, nothing for a future writer to remember, and it
      fixes the multi-device case invalidation never could: an In-Charge adds a
      member and the Nazim's open screen updates.

      `109` publishes `org_members`, `programs`, `attendance_records`.
      `test/realtime_publication_test.dart` proves every subscribed table is
      published — **a subscription to an unpublished table fails completely
      silently**, which is exactly how this shipped.
- [x] **7** Offline banner shows while online. ⚠️ I dismissed this as a
      web-only quirk when it first appeared in a Chrome screenshot. It is on
      the device, so it is real and it was my mistake.
- [ ] **31** Prayer alarm carries from one person to ALL. ⚠️ Notification state
      is not scoped to the account — a privacy bug, not a settings bug. **Kept
      here rather than folded into 44**: 44 is "the prayer stack does not work
      at all", this is "it works and reaches the wrong people", and only one of
      those is fixed by making the package run again.

### 2 — Things possible that should not be

- [x] **8** The Nazim can change other people's profile names.
- [ ] **10a** Anyone can edit another person's RSVP answer. ⚠️ **REOPENED
      2026-09-02 — the owner reports it still happening, as an ordinary
      member.**

      **I closed this too early.** The test I closed it on tried `PATCH`
      **only**, and a policy set can be right for one verb and wrong for
      another. That test now covers all three routes, and against the live
      database as a member account **all three are refused**:

      | Route | Result |
      |---|---|
      | `PATCH` another user's row | 204, value unchanged |
      | `INSERT` under another user's id | **403 `42501`** RLS violation |
      | `DELETE` another user's row | 204, row still present |

      Also verified: `mine` is filtered `.eq('user_id', me)`; `respond()` writes
      only `me`'s row; `onRespond` captures its own `post.id`; all four wall
      screens pass the real profile as viewer.

      **FOUND, 2026-09-02 — and it was never an RLS bug.** The owner described
      what he actually did: opened the wall, scrolled to OLD posts, and tapped
      "I'll be there" at random. **Nothing gated the RSVP strip on the
      programme's date.** Every one of those taps recorded a real answer against
      a gathering that had already happened, into the shared tally the In-Charge
      reads as expected attendance.

      So "anyone can edit the confirmation" was right about the harm — a count
      everybody sees, changed by anybody — and the wrong diagnosis sent two
      investigations after a row-level bug that does not exist.

      **Fixed:** every wall query now selects `programs(name, held_on)`,
      `WallPost.invitationClosed` compares by DAY (a gathering held today stays
      answerable all day), and the strip disables its chips and says "This
      gathering has passed." The tally stays visible — it is the record the
      In-Charge checks against who actually came. `test/providers/
      rsvp_expiry_test.dart` covers the boundary, including the instant-vs-day
      trap that would close an invitation on the morning of its own gathering.

      Previous (wrong) closure, kept because the reasoning error matters:
      **VERIFIED AGAINST THE LIVE DATABASE — it cannot happen.** Reading the file again could not
      settle it, so there is now a live integration test that takes a real row
      belonging to somebody else, PATCHes it, and asserts the VALUE did not
      move. It ran against a real row and the answer held. (A 204 alone would
      have proved nothing — RLS makes the row invisible to the UPDATE rather
      than erroring — and the test skips loudly rather than passing green when
      there is no other-person row to aim at.) No Dart path writes another
      person's row either: `respond()` filters on `user_id = me` and the column
      grant allows only `response`. Most likely read: the tally line shows
      everyone's answers, which looks like editing them.
- [x] **17** Any Roufka is added straight into Zaati Aanat. **FIXED — needs
      `113_a_roofka_is_a_zaati_contributor.sql` run.** `finance_members` had no
      link to `profiles` at all, so the Finance Roufka retyped names the
      organisation already held and a promotion reached the Zaati grid only if
      somebody remembered. The table now carries `profile_id`, an AFTER UPDATE
      trigger on `profiles.role` adds on promotion and **retires** (never
      deletes) on demotion, and the patch backfills every Roofka already
      promoted. Hand-typed rows are ADOPTED by name rather than duplicated —
      two rows for one contributor is a total counted against two names.
- [x] **28** Org-wide search reaches most roles. Nazim only; an In-Charge's
      search limited to their own circle.
- [x] **39** The Nazim's wall offers its options to Roufka rather than
      In-Charges. **FIXED — needs `114` run.** `wall_select_org` tested the
      RANK alone, which also swept in the unassigned Roufka — somebody promoted
      and holding nothing, which is exactly who `isUnassignedRoofka` names. Now
      gated on holding a responsibility. **Assumption, stated in the patch so
      it can be overruled in one line:** "In-Charges" is read as everyone
      holding something, so the Finance and Library Roufkas keep the org
      noticeboard; only Roufkas holding nothing lose it. `trigger_wall_notify`
      moved with the policy — a notification to a post you cannot open is
      worse than silence.

### 3 — Navigation and reach

- [x] **11** Honours does not open from the bottom nav.
- [x] **12** Member → More → Badges throws to the home screen.
      ⚠️ 11 and 12 are likely one router-guard cause. Check the guard first.
- [x] **14** Many screens have no back option.
- [x] **33** Cannot drill into the audit log. **FIXED.** The row was a lossy
      summary — `_describe` picks ONE field out of the JSONB `details`, and the
      model threw away `target_table`, `target_id` and the rest of `details`
      entirely. All three are parsed now, and the row opens a sheet showing
      every recorded key/value, the actor, the exact timestamp and the target.
- [x] **32** Org search results cannot be drilled into. **FIXED.** Member rows
      push `MemberDetailScreen` (no route needed — the rosters push it too).
      Programme rows push the attendance sheet under the VIEWER's own shell
      root, and are untappable for the three roles that have no such route
      rather than pushing something the router would bounce.
- [x] **42** Guest account: drill-down and linking wrongly wired. **FIXED with
      13 — needs `112` run.** Root cause was one line: a physical book had
      `onTap: null`, so half the catalogue was a list a guest could read and
      never touch.
- [x] **9** Library missing from the Pocket IC and Circle IC sections.

### 4 — Missing capability

- [x] **2** Cannot change a member to Shaheen. `org_members.rank` is set only at
      creation; `set_member_rank` is wired to `roofka`/`member` on `profiles`,
      a different thing. No path exists at all. The Rudad counts Shaheen, so
      this is not cosmetic.
- [x] **4** Pocket In-Charge has no profile management.
- [x] **35** No password recovery — wants forgot-password, OTP and magic link.

### 5 — Attendance

- [x] **3** A newly added member shows under "missed a program".
      `absentFromLastProgram` compares roster against marks with no regard for
      whether the person joined AFTER that programme.
- [x] **37** What happens when attendance is saved and the programme has ended?
      Wants a toggle. **FIXED.** Answer to the question as asked: nothing
      happened — the roster stayed fully editable with a live Save button
      forever, and that roster IS the record the Rudad, the streaks and the
      leaderboard are built from. It now opens LOCKED when the programme has
      been held **and** somebody has already marked it, with a lock/unlock
      action in the header. Never locked on an unmarked roster: that is work
      outstanding, not a record, and locking it would lock the In-Charge out of
      the only thing the screen is for. Checkboxes, All/None and the guest
      stepper all disable rather than swallow the tap.

### 6 — Finance  ⚠️ money model, handle as carefully as 105

- [x] **19 / 20 / 21** **Cage the Zakat.** Out of the grand total, out of the
      carry-forward, its own section on the statement. `99e` currently counts
      `zakat_transactions` into `finance_monthly_summary` AND
      `carry_forward_balance`. Removing it from one and not the other is the
      same double-count shape as the Markaz bug. **One change, or none.**
- [x] **16** One Muawein may give Fund, Aanat or a Special Cause — a toggle
      that files it to the right place. **FIXED.** The log sheet on the Aanat
      roster now carries an Aanat · Fund · Cause segmented control, with a
      cause picker when Cause is chosen (Save is disabled until one is, rather
      than failing after the tap). Only Aanat upserts — `aanat_collection` is
      one row per person per month so a repeat is a correction, while Fund and
      cause gifts are events and collapsing two onto one row would erase one.
- [x] **18** Zakat name field should autofill from names already entered; no
      match means a plain add. **FIXED.** `RawAutocomplete` over the distinct
      donor/payee names already on that year's ledger, newest first.
      `RawAutocomplete` and not `Autocomplete` so the existing controller and
      validator survive — and a name matching nothing is still accepted, which
      is what keeps this an autofill rather than a picker.
- [x] **22** When a month is closed, does it auto-refresh? It just shows a lock.
- [x] **36** Why is there a delete option after a month is closed, and how does
      the Nazim "flag for the Nazim"? **BOTH ANSWERED.**

      *Delete after close:* already fixed in an earlier pass — a closed month's
      row no longer swipes at all (`finance_expenses_screen`), because
      `guard_closed_month` refuses the write and the gesture used to end in an
      error after the row had animated away and come back.

      *The flag:* **it was write-only, and that is the whole bug.** Finance
      raises `flagged_for_nazim` from the expense form and the expense card,
      the detail screen renders it, and **no screen the Nazim had ever selected
      on it** — so the answer to "how does the Nazim flag for the Nazim" is
      that they never did and never could. Added `flaggedExpenses`, a
      "Flagged for you" screen at `/nazim/finance/flagged`, and an alert row on
      the Nazim's finance overlay that appears only when something is actually
      flagged. The Nazim also gets their own `expenses/:id` route — `/finance`
      is a department root the guard bounces them out of, so without it the row
      could only lead somewhere they are thrown out of.
- [x] **25** An overspend / credit-and-debit view so going over budget is
      visible. **FIXED with 46, on `/finance/charts`.** Overspending is the one
      finance fact invisible from a balance — a branch can sit comfortably in
      credit having broken three ceilings, because a ceiling is a promise about
      a category and the balance only knows the total. So the running balance
      and the broken ceilings are on one page, in that order, with the budget
      list sorted over-first instead of by scope name.
- [x] **41** Bazm IC dashboard shows two boxes for the same expense review.
- [x] **24** Finance bulk-select by long press does nothing, or cannot be found.
      Owner: *"it's for bulk choosing but it doesn't do anything, or I can't
      figure out how."*

### 7 — Library

- [x] **13** A physical book warns instead of letting a member request it.
      **FIXED — needs `112_a_reader_may_ask.sql` run.** New `book_requests`
      table with RLS, and a librarian queue at `/library/requests`. The old
      trailing button — whose entire function was an info box saying "ask the
      Library In-Charge" — is gone; the row opens a sheet that does the asking.
      A request is deliberately NOT a loan and never moves an availability
      count. A guest may ask too; the In-Charge decides.
- [x] **38** "Available stock" should open an overview: PDFs, shelf books,
      counts. **FIXED.** It was the one cockpit card with no tap target. Now
      `/library/stock`: a totals band, shelf books sorted scarcest-first with
      "n of m", and PDFs flagged when catalogued with no file uploaded — the
      one stock problem a count cannot show.

### 8 — Wall and RSVP

- [x] **10b** RSVP should read `[programme: name (4 coming)]`, and tapping it
      opens who is coming and who is not. **FIXED.** The programme name is now
      embedded on every wall query (five call sites — the wall has no single
      owner, which is the structural finding in `AUDIT.md`), the strip reads
      `name · 4 coming`, and it opens a sheet grouped call-me-first, then
      coming, then the rest. The chevron appears only once somebody has
      answered. Answers are public by design — `wall_rsvp_select` already
      allowed exactly this.
- [x] **29** The Nazim wants a view over the OTHER circles' walls — latest post
      per circle and how many replied. **FIXED — needs `114` run.** No policy
      change was required: `wall_select_circle` has led with `is_nazim()` all
      along. What was missing was one call instead of one per circle —
      `circle_wall_overview()`, **SECURITY INVOKER**, so it is a convenience
      over rows the caller may already read and a no-op for anyone else.
      Silent circles keep their row: a wall that has gone quiet is the finding,
      and a JOIN would have dropped exactly that row.

### 9 — Design

- [x] **15** **DONE.** The leaderboard was the LAST thing on the screen, in
      grey, below three tiers of badges — the one section about other people,
      buried under everything about you. It is now first, with a podium in the
      app's own gradient: second-first-third left to right, first larger and
      centred, ranks 4+ as the existing rows underneath. **Not gold/silver/
      bronze** — metallics belong to a register this app does not use and two
      of the three are low-contrast on both surfaces, so rank is carried by
      size and position with the palette's tints reinforcing it. Prayer is
      still never ranked; moving the section did not widen it by one field.
      `layout_overflow_test` gained six podium cases and immediately caught a
      real 4.4px overflow in `StreakBadge` at 320dp ×1.6.

      Original ask: Honours redesign: leaderboard on top with real colour, then
      achievements below.
- [x] **43** Guest dashboard: drop the Islamic date card. Prayer and Qibla only
      — the date is already in the header and lives in the More tab.

### 10 — Reopened

- [x] **23** Achievement repeat. **FIXED — needs `110` run, then device
      verification.**

      Both previous attempts kept the "already seen" list ON THE PHONE, in a
      Hive box — first one key for the whole device, then one key per user id.
      The second reads correctly and still failed on the owner's device, and
      re-checking every step found nothing wrong with it: the box IS opened
      before `runApp`, the ids ARE the stable `achievements.id` and not
      per-award row ids, and nothing clears the box on sign-out.

      **Because the list was never the problem — its location was.** "Has this
      person been congratulated" is a fact about the person. On the device it
      is destroyed by a reinstall, by cleared app data, by a Hive write that
      never flushed, and by the ordinary case of a second phone. None of those
      report anything; the parade just plays again.

      `110` adds `member_achievements.celebrated_at` and backfills every
      existing award as celebrated, so the "a fresh device is not a parade"
      rule is now settled once instead of re-decided from an empty local set on
      every device. The Hive box, the per-user key and the special case are all
      deleted — `main.dart` no longer opens the `engagement` box at all.

### Waiting on the owner to point at a screen

- [x] **26** Overflow — **owner answered: the selector in the Nazim section
      where you give a responsibility.** Reproduce at ×1.3 and ×1.6 text scale;
      `layout_overflow_test.dart` already covers a "role-assign confirm dialog"
      but evidently not the selector itself.
- [ ] **27** "Should be able to see what is what" — **owner: hunt it down
      yourself.** Treat as unspecified until a screen is identified; do not
      guess a meaning and build to it.

---

## Raised after the first triage

- [ ] **44** ⚠️ **Qibla, prayer times and the prayer alarm do not work at all,
      and those screens need a whole revamp.**

      **This was predicted and written down, and it still shipped.** LOGS.md
      §0b says in so many words: `flutter_qiblah` had to go 2.1 → 3.2 to make
      Android build (the 2.x package used the removed v1 embedding), which
      dragged `geolocator` 10 → 14 and `share_plus` 9 → 10 — and that
      *"Qibla, every CSV export and the finance PDF all sit on freshly-upgraded
      ground. Try those first."* `flutter analyze` was clean because the seven
      symbols the app uses still exist; behaviour was never checked on a
      device.

      So handle this as a **package-upgrade regression first and a redesign
      second** — and check the CSV exports and the finance PDF in the same
      pass, since they sit on the same upgrade and nobody has run them either.

      Items **31** and **40** live under this one but keep their own lines —
      making the package run again does not scope a notification to an account.
- [ ] **40** The prayer tune does not ring, and cannot be changed. Check it
      under 44 first: a package that is not working at all cannot be assessed
      as a settings gap.
- [ ] **45** Screens repeat for no reason, too many tabs are useless, and some
      functions are scattered. Needs an information-architecture pass over the
      whole nav, not per-screen edits. Related: 41 (two boxes, same function),
      9, 11, 12, 14.

      **⚠️ NEEDS THE OWNER, AND DELIBERATELY LEFT OPEN.** Every named instance
      of scattering is now closed — 41, 9, 11, 12, 14, plus this pass's 13, 32,
      33, 36, 38, 42. What remains is the general complaint, and the tab sets
      it points at are 4–5 items each with no duplicate destination between
      them. Removing a tab the owner uses daily because it looked redundant
      from here is the owner's call, not mine: **name which tabs feel useless
      and which screens feel repeated, and it takes an afternoon.**
- [x] **46** **DONE — `/finance/charts`, linked from Finance ▸ More.** Four
      sections: in-against-out across twelve months (the existing `YearStrip`),
      a running-balance line, budgets sorted over-first, and where the money
      went by category. **No chart library.** `fl_chart` was removed in an
      earlier pass for being declared and imported by nothing; the one thing
      not already drawable is a polyline, and that is a forty-line
      `CustomPaint` beside the ring painter and the Qibla dial. The zero line
      is drawn — a balance chart without it is a shape with no meaning.

      Original ask: Finance wants a **charts-only page** that explains everything
      thoroughly — the owner's judgement is that this beats scattering figures
      through the existing screens. Related to 25 (overspend view) and 21. 
---

# Forensic audit findings

From the full-codebase audit (`AUDIT.md`). Numbered `A#` so they never collide
with the device-test items above. **Pass 1 of 8 complete — `lib/core/` only.**
Every finding below carries a file and a line number; anything I could not pin
to a line is not here.

## CRITICAL — data loss and wrong attribution

- [ ] **A1** `lib/core/offline_queue_service.dart:84` + `session_service.dart:58`
      — **queued offline writes replay under whoever signs in next.** The queue
      is device-scoped and deliberately survives sign-out. User A works offline,
      signs out, B signs in, network returns → A's rows are POSTed with **B's
      token**. Either RLS refuses and **A2 deletes A's work silently**, or they
      land attributed to A but authored by B. The app explicitly supports shared
      phones, so this is the normal case, not a corner one. The sign-out dialog
      describes the bug as a feature.
      **Fix direction:** stamp each queued row with the uid that enqueued it and
      refuse to replay rows belonging to anyone but the current user.
- [ ] **A2** `lib/core/offline_queue_service.dart:110-113` — **every
      `PostgrestException` deletes the queued row.** The reasoning ("the server
      will say no again") holds for a constraint violation and fails for an
      **expired JWT**: PostgREST answers 401 as `PGRST301`, which arrives as a
      `PostgrestException`, not an `AuthException`. A session that expired while
      offline therefore drops the whole queue on first reconnect, silently.
      **Fix direction:** treat `PGRST301`/401 as retryable; only drop on codes
      that are genuinely permanent (23xxx, 42xxx).

## HIGH

- [ ] **A4** `lib/core/storage.dart:125` — `uploadBookPdf` deletes the previous
      PDF through an **unguarded** `_deleteByUrl` (no try/catch, unlike
      `deleteAvatar:272-278` which guards this exact case and explains why). An
      RLS refusal on the delete throws *after* the new upload succeeded, so the
      caller sees failure, the row keeps the old URL, and the new object is
      orphaned in a public bucket.
- [ ] **A5** `lib/core/finance_report.dart:164-172` — the report CSV is written
      by a hand-rolled writer whose `_cell` pushes numbers through
      `amountOnly()`, so every figure lands as a quoted string `"61,985"`. The
      spreadsheet cannot sum, sort or chart it — which is the CSV's entire
      stated purpose (line 15). `csv_export.dart` already uses `package:csv`
      properly; this is a second, worse writer.
- [ ] **A10** Unchecked `as Map<String, dynamic>` on RPC results, **6 sites**:
      `finance_repository.dart:40, 49, 58, 86, 193` and
      `zakat_repository.dart:40`. A `RETURNS json` function yields SQL NULL when
      nothing matches, giving a `_TypeError` inside the provider. The correct
      defensive shape is already in the same file at
      `finance_repository.dart:78`.
- [ ] **A11** `lib/core/repositories/finance_repository.dart:160-165` —
      `.upsert(..., onConflict: 'year')` on `opening_balances`.
      `ON CONFLICT DO UPDATE SET` names every payload column and privileges are
      checked at plan time, so column-list `GRANT`s make this fail with an error
      naming a column the user never touched. **This exact pattern already broke
      `wall_post_responses`** and was rewritten as insert-then-update-on-23505.
      Verify against the grants before changing anything.
- [ ] **A13** `lib/core/repositories/organization_repository.dart:123-126` —
      `reassignMemberToPocket` writes `pocket_id` and leaves `circle_id` stale,
      so moving someone to a pocket in another circle puts them on two circles'
      lists. Patch `108` exists to keep exactly these two columns in step, but
      it triggers on `profiles` and this writes `org_members` directly, around
      it.
- [ ] **A15** `lib/core/secure_session_storage.dart:63` — the `_storage.read`
      that decides whether to migrate sits **outside** the try/catch below it.
      A corrupt Keystore entry (happens after some OS upgrades and biometric
      resets) throws out of `initialize()`, out of `Supabase.initialize()`, and
      **the app cannot start** — before `runApp`, so there is no error screen.

## MEDIUM

- [ ] **A3** `lib/core/search_query.dart:85-90` — typing `0`, `92` or `0092`
      into any search box normalises to the empty string, and an empty needle
      matches everything, so **every record with a phone number matches**. The
      list looks unfiltered while showing a query. `0` is a plausible first
      keystroke for a phone number.
- [ ] **A6** `lib/core/money.dart:29` — a flat trend returns `isUp: true`, so
      the finance dashboard shows a **green up-arrow next to the word "level"**.
      The record has no third state.
- [ ] **A7** `lib/core/app_feedback.dart:124-182` — `showError` offers a retry
      button but sets no `duration`, inheriting the 4-second default. The action
      vanishes before an unfamiliar message can be read.
- [ ] **A9** `lib/core/islamic_calendar.dart:88-98` — `hijriMonthGrid` is
      **Monday-first**. If the weekday header in
      `features/utilities/islamic_date_screen.dart` is Sunday-first (the
      conventional Islamic layout) every date is one column off, silently, all
      month. Confirm the header before changing either side.
- [ ] **A12** `lib/core/repositories/zakat_repository.dart:72` —
      `fetchMarkazSubmissions` reads the whole table with no period scope and no
      limit, breaking the ledger rule `paged.dart:27-36` states in so many
      words.
- [ ] **A14** `lib/core/repositories/organization_repository.dart:117-121` —
      `approveExpense` stamps `submitted_at` from the **client clock**. An
      approval audit time should come from Postgres.
- [ ] **A16** `lib/core/connectivity_service.dart:12` — `isOnline` is derived
      from whether a network *interface* is attached, never from reachability.
      Captive portals, hotel wifi and a mobile connection with no balance all
      report online. **Prime suspect for item 7** — check
      `widgets/offline_banner.dart` alongside it.
- [ ] **A17** `lib/core/connectivity_service.dart:10` — the `StreamSubscription`
      is never stored or cancelled, and `syncPending()` has no re-entrancy
      guard, so connectivity flapping runs overlapping drains that can insert
      the same queued row twice.
- [ ] **A18** `lib/core/offline_queue_service.dart:104-105` — a queued `update`
      with no `id` throws on the cast, is swallowed by the bare `catch` at 114,
      and returns — wedging that row at the head of the queue **forever** and
      blocking every later write behind it.
- [ ] **A19** `lib/core/storage.dart:253, 299` — avatar and wall-image uploads
      pass no `FileOptions`, so content type is inferred from an extension that
      `_extensionOf:176` may itself have coerced to `.jpg`. Book and report PDFs
      set it explicitly; the file disagrees with itself.

## ACCESSIBILITY

- [ ] **A8** `lib/core/app_feedback.dart:35, 94, 132` — **WCAG 4.1.3 Status
      Messages (AA).** Flutter does not announce `SnackBar` content
      automatically, and none of the three is wrapped in
      `Semantics(liveRegion: true)` or calls `SemanticsService.announce`. A
      screen-reader user gets no confirmation for **any** success, info or error
      in the entire app.

## PERFORMANCE

- [ ] **A20** `lib/core/finance_report.dart:186-193` — four `rootBundle.load`
      plus `pw.Font.ttf` parses (~1-2 MB of TTF) on **every** report build, on
      the cheapest Android the app targets. Cache the four fonts in a lazy
      static. Best effort-to-impact fix found in `lib/core`.
- [ ] **A21** `lib/core/prayer_schedule.dart:74-77` — `slotsOf()` reallocates
      the five-prayer list on every call; `nextPrayerAfter` calls it twice and
      `currentPrayer` again, on a dashboard that rebuilds once a second for the
      countdown.
- [ ] **A22** `lib/core/storage.dart:75` — the cache-buster is written into the
      **stored** URL, so a replaced cover permanently defeats CDN caching for
      every client, not just the uploader. A content hash busts it exactly once.

## DESIGN COHESION

- [ ] **A23** `lib/core/app_feedback.dart` — a private design system parallel to
      the real one: `fontFamily: 'Inter'` plus `fontSize: 13.5`/`13` hardcoded
      at [51-55, 72-77, 109-115, 147-153, 169-175]; `radiusSmall + 2` (a token
      plus an arbitrary number) at [40, 99, 137]; token and raw spacing mixed in
      the same `EdgeInsets` at [37-39, 96-98]. 13.5 is on no type scale.
      Contrast of `colorAccent` on `colorNavy` at [76] is unmeasured and is the
      pairing most likely to fail 4.5:1.

## THINGS TO DELETE

- [ ] **D1** Dead code confirmed by grep across all of `lib`:
      - `lib/core/app_exceptions.dart` — **the whole file (33 lines)**.
        `NotAuthenticatedException` 0 uses, `ClosedMonthException` 0 uses,
        `UnauthorizedRoleException` 0 uses, `OfflineException` used only by the
        next line.
      - `lib/core/offline_queue_service.dart:132` `static const offline` — 0
        uses, and the only thing keeping `app_exceptions.dart` referenced.
      - `lib/core/offline_queue_service.dart:126-129` `clear()` — documented
        "primarily for testing", used by 0 tests and 0 production code.

## DUPLICATION TO COLLAPSE

- [ ] **A24** `lib/core/storage.dart:132-147` and `:263-279` — the same eight
      lines of URL-to-storage-key parsing, differing only by a marker constant.
      The comment at [138-140] justifies the duplication with a premise that is
      wrong: interpolating a `static const` is itself `const`.

---

## Audit Pass 2 — `lib/providers/` (33 files, 7,397 lines)

### ⭐ SOLVED FROM THE DEVICE LIST

- [ ] **7 — SOLVED, cause found. `lib/widgets/offline_banner.dart:17-18`.**
      **It was never connectivity.** The banner "hides" with
      `AnimatedSlide(offset: Offset(0,1))`, which translates it down by **its
      own height (~33px)** — it does not clip, does not `Offstage`, and never
      leaves the tree. But `role_shell.dart:87` places it at
      `bottom: navCapsuleHeight`, and `theme.dart:454` sets that to **76**.
      Sliding down 33px leaves its bottom edge 43px above the screen bottom —
      **still fully visible**, parked on the nav capsule. It shows on every
      launch, online or offline, on every platform. That is why it appeared in
      Chrome *and* on the device, and why my "web-only quirk" call was wrong.
      **Fix:** wrap the `AnimatedSlide` in a `ClipRect` — the clip takes the
      banner's own bounds so a full translation lands outside it and the
      animation survives. Add `ExcludeSemantics(excluding: isOnline)`: today a
      screen reader announces "You're offline" permanently.
- [ ] **28 — located. `lib/providers/search_provider.dart:27-35, 39-47`.**
      `filteredMembers` and `filteredPrograms` have **no role gate at all**,
      while `filteredBooks:57` and `filteredDonations:74` in the same file check
      `canViewLibrary`/`canViewFinance`. The gate belongs beside the two that
      already exist.
- [ ] **8 — located. `lib/providers/nazim_provider.dart:102-116`** plus
      `core/repositories/organization_repository.dart:71-73`.
      `ProfileAdmin.updateDetails` writes `full_name` on **any** profile id, and
      the class doc at [86-87] presents it as intended. ⚠️ It only works because
      a `profiles` UPDATE policy admits the Nazim — check the SQL before
      changing either end.
- [ ] **22 — located. `lib/providers/month_close_provider.dart:342-348`.**
      `_refresh` omits `monthlySummary`, `yearFlow`, `yearToDate` and
      `monthlyReportData`, so the lock appears and every figure around it keeps
      its pre-close value.
- [ ] **19/20/21 — now fully mapped.** Zakat is added into the grand total in
      **four Dart places**, not one: `core/finance_report.dart:71` and `:76`,
      `providers/finance_provider.dart:48` and `:49`, plus `yearToDate:192` —
      and again in the `finance_monthly_summary` view and
      `carry_forward_summary()`. **All of them or none**, or it double-counts
      exactly the way the Markaz bug did.
- [ ] **10a — NOT in the provider.** `wall_provider.respond():439-475` derives
      the row from `currentUserId` on every path and cannot write another
      person's answer. The bug is in the widget offering the control. Look in
      Pass 5.
- [ ] **39 — not a defect, a spec change.** `wall_provider.dart:293-298`
      documents the org wall as deliberately Roufka-and-In-Charges, since every
      In-Charge holds the Roufka rank. Changing the audience is a decision, not
      a fix.

### HIGH

- [ ] **A25** `lib/providers/collection_provider.dart` — **items 1/6 on the
      money screen.** All eight write methods invalidate only their own
      period-scoped list. **None** invalidates `monthlySummary`,
      `carryForward`, `yearFlow`, `yearToDate`, `donationVelocity`, `aanatRate`
      or `financeHealth`. Log a donation and the balance, carry-forward and
      collection rate keep showing the figure from before the payment.
- [ ] **A26** `lib/providers/rudad_provider.dart:279, 315` — the upsert conflict
      target `report_type,circle_id,pocket_id,month,year` contains **two
      nullable columns**, and exactly one is ever set. **Postgres treats NULLs
      as distinct in a UNIQUE index**, so unless it was declared
      `NULLS NOT DISTINCT` (PG15+) or as partial indexes per scope, two saves of
      the same report **do not conflict and a second row is inserted**.
      Symptom: duplicate drafts, and a submission that does not replace its
      draft. ⚠️ Confirm the constraint before touching the Dart.
- [ ] **A27** `lib/providers/expense_admin_provider.dart:539 + 598-609` — the
      parent expense is inserted with `is_split: true` and the split lines go in
      a **separate, unguarded statement**. If it fails, the expense claims to be
      split and has no lines — and `expense_category_totals` excludes split
      parents and counts lines, so the money disappears from the category
      breakdown the monthly report is built from. The file names this danger at
      [466-467]. Needs one RPC, not two statements.
- [ ] **A28** `lib/providers/nudge_provider.dart:26` — `sender_name` is read
      with a **non-null cast** from a `select('*')`, and nothing in this file
      ever writes such a column. If `nazim_nudges` has no `sender_name`, every
      nudge throws on parse and the banner never appears. Verify against schema.

### MEDIUM

- [ ] **A29** `lib/providers/auth_provider.dart:73-78` — `isAwaitingProfile` is
      true whenever the profile provider is in an **error** state, so a signed-in
      user whose profile fetch failed on a bad connection is shown the
      "waiting for approval" screen instead of an error with a retry.
      Fix: `&& !async.hasError`.
- [ ] **A30** `lib/providers/wall_provider.dart:267-279` — the RSVP tally query
      has `.limit(kPageSize)` and **no `.order()`**. A LIMIT without an ORDER BY
      returns an arbitrary 50 rows, so on a busy wall the tallies belong to a
      random subset: some visible posts show no count at all. The companion
      query two lines below *is* ordered.
- [ ] **A31** `lib/providers/tasks_provider.dart:86-91` — **inconsistent
      comparator.** With both `dueDate`s null it returns `1` for `(a,b)` and `1`
      for `(b,a)`, breaking the antisymmetry `List.sort` requires. Affects every
      task with no due date, which is most personal tasks. Return `0`.
- [ ] **A32** `lib/providers/member_provider.dart:202, 204` — `as int?` where
      the rest of the codebase uses `as num?`. A Postgres `numeric` arrives as a
      **double**, `double as int?` is null, and `?? 0` makes it a silent zero.
      This is the very field that already shipped a wrong leaderboard.
- [ ] **A33** `lib/providers/member_provider.dart:324-327` — `updateOwnProfile`
      writes `'phone': phone` unconditionally, so passing null to mean
      "unchanged" **wipes the number**. `auth_repository.updateOwnDetails:54-57`
      does the same job with `if (phone != null)`. Two paths, one table,
      opposite meanings for null.
- [ ] **A34** Invalidation gaps beyond items 1/6, each verified:
      `circles_provider.dart:35-41` rename never reaches `circleById` ·
      `pockets_provider.dart:73-76` rename and `:89-96` restore never reach
      `pocketById` — **the screen where Restore lives** ·
      `zakat_provider.dart:154, 165, 171` three writes, none reaches
      `zakatBalance`, the outstanding-debt card the screen exists for ·
      `budget_provider.dart:135-144` `decide()` refreshes
      `now.year/now.month` instead of the month the request was for.
- [ ] **A35** `lib/providers/notifications_provider.dart:107` — the realtime
      callback calls `invalidateSelf()`, which re-runs `build()`, which
      **tears down and recreates the channel on every notification**. Events in
      the gap are lost.
- [ ] **A36** `lib/providers/prayer_log_provider.dart:38, 92` — the prayer log's
      day is the **device-local** date on both read and write, while the streak
      is computed in Postgres. A member in another timezone logging at night
      files to the wrong day and the streak disagrees with the checkboxes.
      Related to item 44.
- [ ] **A37** `lib/providers/month_close_provider.dart:283-285` — `closeMonth`
      is `Future<dynamic>` fed straight into `(v as num?)`. If `close_month()`
      is `RETURNS TABLE` rather than scalar this **throws after the month is
      already closed**, showing a failure for an action that succeeded.
- [ ] **A38** `lib/providers/settings_provider.dart:28` — `row['value'] as String`
      non-null. One NULL settings value throws inside a `keepAlive` provider, so
      the failure lasts the whole app session.
- [ ] **A39** `lib/providers/audit_provider.dart:88-91` — `loadMore` sets state
      then `rethrow`s; fired from a scroll listener without an await, that is an
      **unhandled async error**.

### CROSS-CUTTING (each is one fix applied N times)

- [ ] **A40 — client-clock timestamps, 13 sites.**
      `organization_repository.dart:120` · `zakat_repository.dart:52, 97` ·
      `tasks_provider.dart:64` · `prayer_log_provider.dart:38, 92` ·
      `collection_provider.dart:425, 447, 486, 521, 542` ·
      `expense_admin_provider.dart:513` · `rudad_provider.dart:327` ·
      `library_provider.dart:251, 263`.
      Two harms: an audit or submission time a wrong device clock falsifies, and
      a **local date** deciding which month a financial record belongs to.
- [ ] **A41 — errors matched by searching message text, 3 sites.**
      `collection_provider.dart:25` (`'is closed'`) ·
      `month_close_provider.dart:353` (`'still with the Bazm In-Charge'`) ·
      `core/supabase_service.dart:48` (`'23505'`). Reword the SQL and the UI
      silently degrades to a generic error.
- [ ] **A42 — bare `profiles(...)` embeds still live, 4 sites.**
      `audit_provider.dart:75` · `promotions_provider.dart:77` ·
      `nazim_provider.dart:247` · `expense_admin_provider.dart:439`.
      `expenses`, `tasks` and `wall_posts` each broke exactly this way — the
      last because a **junction table** made a single-FK embed ambiguous. Adding
      any table that references both ends breaks these totally and silently.
- [ ] **A43 — `DateTime.now()` captured in a provider body, 8 sites.**
      `search_provider.dart:76` · `finance_attention_provider.dart:61` ·
      `nazim_provider.dart:243` · `finance_provider.dart:75, 151, 181, 235`.
      Cached with the provider, so each keeps serving last month after midnight
      on the 1st.
- [ ] **A44 — author identity passed as a parameter, 3 sites.**
      `announcements_provider.dart:38` · `tasks_provider.dart:41` ·
      `members_provider.addCircleMember`. RLS rejects a wrong value so it is
      safe, but the API invites the mistake and the refusal is opaque.

---

## Audit Pass 3 — `lib/app/` (router, theme, app)

### ⭐ FIVE MORE DEVICE ITEMS SOLVED

- [ ] **11 + 12 — ONE BUG, and it is a missing path prefix. Two call sites.**
      Honours is registered at `router.dart:656` as `path: 'honours'` **nested
      under `Routes.member`**, so the real path is `/member/honours`.
      * `member_dashboard.dart:529` — `memberTab` case 1, **the bottom-nav
        Honours tab** — navigates to `'/honours'`. → **item 11**
      * `member_more_screen.dart:63` — **More → Badges** — navigates to
        `'/honours'`. → **item 12**
      * `member_dashboard.dart:140` gets it right: `'${Routes.member}/honours'`.

      `/honours` matches no route, so the redirect at `router.dart:261` sends
      the user to `dashboardFor(profile)` — **silently bounced to the home
      screen**, which is item 12's report word for word.
      **Fix: change those two strings to `'${Routes.member}/honours'`.**
      I checked every other navigation literal in the app (~70 of them); they
      all interpolate a `Routes.` constant and all resolve. This is the only
      hand-written path that lost its prefix.
      ⚠️ Add a guard test: a wrong path string is invisible to the analyzer and
      looks like a working button.

- [ ] **33 / 32 / 42 — all three are the same thing: the route was never
      registered.** Not broken wiring — a missing screen.
      * `router.dart:395` `nazim/audit` has **no `:id` child** → item 33,
        "cannot drill into the audit log".
      * `router.dart:327` `Routes.search` has **no children** → item 32,
        "org search results cannot be drilled into".
      * `router.dart:300` `Routes.guest` has **no children** → item 42.
      Each needs a route *and* a detail screen.

### MEDIUM

- [ ] **A45** `lib/app/router.dart:241-255` — while `currentProfileProvider` is
      in an **error** state the redirect treats it as signed out and sends the
      user to `/login`, so a failed profile fetch logs them out of the UI
      without signing them out of Supabase. Same root as **A29**.

### GAP (not a defect)

- [ ] **A46** `lib/widgets/app_bottom_nav.dart:89-93` — only the member tab set
      has an Honours tab, and the route guard bars an In-Charge from `/member/*`
      entirely. So **an In-Charge has no route to their own honours**, though
      `role_shell.dart:52-53` notes staff attend programmes and earn badges like
      anyone else. Related to item 15 (Honours redesign).

### ACCESSIBILITY — measured, not guessed

- [ ] **A47** `lib/app/theme.dart:29` — **WCAG 1.4.3 (AA) FAIL.**
      `colorTextMuted` `#8B9CB0` on `colorSurface` `#F7FAFD` = **2.69:1**.
      AA needs 4.5:1 for body text and 3:1 for large; this fails both, and the
      token is described in the file as "light caption grey" — captions and
      timestamps are exactly what it colours. Only **4 files** use it, so the
      fix is contained. About `#6B7C90` clears 4.5:1 on the same surface.
- [ ] **A48** `lib/app/theme.dart:24` — **WCAG 1.4.3 (AA) FAIL for text.**
      `colorWarning` `#F59E0B` on white = **2.15:1**, used in **14 files**. Fine
      nowhere, strictly: as text it fails 4.5:1, and as a non-text UI indicator
      it still misses 1.4.11's 3:1. Each of the 14 sites needs classifying as
      icon, border or text before changing the token.
      ✅ Checked and PASSING, so nobody wastes time on them:
      `colorTextSecondary` on surface = 5.01:1 · `colorAccent` on `colorNavy`
      = 7.14:1 (this clears the pairing **A23** flagged as most at risk).

### DESIGN COHESION

- [ ] **A49** `lib/app/theme.dart` — **six colour values are aliased under two
      or three names each**, so the token names look semantic and are not:
      `#90E0EF` = `colorAccentLight` / `colorGold` / `colorDarkTextSec` ·
      `#00B4D8` = `colorAccent` / `colorPositive` / `colorStreak` ·
      `#0077B6` = `colorPrimary` / `colorInflow` / `colorEmber` ·
      `#E63946` = `colorRed` / `colorOutflow` ·
      `#0E4EB2` = `colorViolet` / `colorDarkCardElev` ·
      `#03045E` = `colorNavy` / `colorTextPrimary`.
      "Make positive greener" would move the streak flame and every major
      achievement badge with it. ⚠️ `colorSuccess` `#10B981` is the only actual
      green and is **not** what `colorPositive` points at.
- [ ] **A50** The type scale is subverted by `copyWith(fontSize:)` in **11
      places**, adding off-scale 11.5 / 12.5 / 13.5 / 14.5 steps —
      `theme.dart:339, 869, 989` (three of them inside the theme file itself,
      which is how the practice spread) · `core/app_feedback.dart:52, 111, 149`
      · `widgets/app_card.dart:206, 217` · `widgets/daily_hadith_card.dart:325`
      · `widgets/prayer_times_widget.dart:189` ·
      `widgets/primary_button.dart:157`.

---

## Audit Passes 4–5 — `lib/models/` (15 files) and `lib/widgets/` (45 files)

### ⭐ TWO MORE DEVICE ITEMS SOLVED

- [ ] **24 — SOLVED, and both halves of your sentence are explained.**
      `lib/features/finance/aanat_tab.dart:157` and `:185-190`.
      The long-press **does** exist and **does** work — `_logMany` opens a bulk
      month sheet. Two things defeat it:
      1. **`onLongPress` is null when `readOnly` is true**, and
         `nazim_finance_screen.dart:77` builds `AanatTab(readOnly: true)`.
         Signed in as **Nazim**, long-press is deliberately disabled — *"it
         doesn't do anything"*.
      2. **The hint "Long-press a name to log several months at once." is
         rendered unconditionally**, `readOnly` included. So the Nazim is told
         to use an affordance that was switched off for them.
      3. Even for Finance it sits at the **bottom of the entire scrolling
         list**, past every circle and the grand total — *"or I can't figure out
         how"*.
      ⚠️ The file's own comment at [149-153] says this exact dead-affordance
      class was already fixed for `fund_tab` and `special_causes_tab` by nulling
      the callback — and then left the hint advertising it.
      **Fix:** hide the hint when `readOnly`, and move it to the top of the list
      (or onto the row itself) for Finance.

- [ ] **26 — SOLVED. `lib/features/nazim/role_assignment_screen.dart:307-317`.**
      `_PocketPicker` renders `Text('${p.name}  ·  ${p.circleName}')` inside a
      `DropdownMenuItem` with **no `TextOverflow.ellipsis` and no
      `Expanded`/`Flexible`**. `DropdownButtonFormField` lays the selected item
      out in a `Row` with a trailing icon and does not clip, so two names plus a
      separator overflow at 1.3 and 1.6 text scale. `_CirclePicker:284-291` has
      the same shape with one name, so it needs a longer name to trip.
      ⚠️ `layout_overflow_test.dart` already covers the **confirm dialog** on
      this screen at ×1.3 and ×1.6 — but not the pickers. Add them when fixing.

### ⚠️ 10a — NOT REPRODUCIBLE IN THE CLIENT

- [ ] **10a** I could not find a code path that writes another person's RSVP.
      `wall_provider.respond():439-475` derives the row from `currentUserId` on
      every branch. `rsvp_bar.dart` nulls `onRespond` whenever the viewer may
      not answer and passes only the answer value. Both call sites
      (`wall_post_card.dart:201`, `member_dashboard.dart:361`) hand it the
      current user's own `mine`.
      Three things to check instead, in this order:
      1. **The live RLS policy.** The repo says `wall_rsvp_update` is
         `USING (user_id = auth.uid())`. Confirm that is what the database
         actually holds — the files have drifted from the database before
         (`107` found `rank_position` vs `position` that way).
      2. **A30** — the tally query is `.limit(50)` with **no `.order()`**, so on
         a busy wall `mine` can be wrong and a chip can render in the wrong
         state. That would look like somebody else's answer.
      3. **A reproduction.** Which screen, whose post, and what changed.

### HIGH

- [ ] **A51** `lib/models/` — **`as int?` on numeric fields, 12 sites.** A
      Postgres `numeric` or computed aggregate arrives as a **double**, and
      `double as int?` is null, which the trailing `?? 0` turns into a **silent
      zero**. The safe idiom `(x as num?)?.toInt()` is already used correctly in
      `budget.dart:82-83`.
      `achievement.dart:73` · `book.dart:88, 96` ·
      `member_engagement.dart:51, 52, 55` · `org_member.dart:94, 95` ·
      `pocket.dart:53` · `program.dart:91, 92` ·
      `rudad_report.dart:138, 149, 150` (+ **A32**).
      ⚠️ `program.attendance` and `pocket.member_count` matter most — both are
      computed server-side and both are numbers a reader trusts without
      question.

### MEDIUM

- [ ] **A52** `lib/models/expense.dart:121, 187` — `(json['amount'] as num)`
      non-null. A NULL amount throws and takes the **whole expense list** down
      rather than one row. Every other money field goes through a `_num()`
      helper that tolerates null.
- [ ] **A53** `DateTime.now()` inside model getters, **8 sites**, so the device
      clock decides derived state: `book_loan.dart:45, 48, 54, 57` (overdue,
      days out, days until due) · `member_engagement.dart:45` ·
      `task.dart:52, 57` · **`profile.dart:59` (`isInHandover` — a role-handover
      grace window)**. Display-only (RLS re-checks server-side), but a library
      book's overdue status can be changed by changing the phone's date.
- [ ] **A54** `lib/models/budget.dart:19-21` — `BudgetScope.fromWire` falls back
      to `circle` for any unknown value, so a scope added in SQL and not here
      renders **every such row as "Circle"** — silently and plausibly.

### ACCESSIBILITY

- [ ] **A55** **Only 5 of 45 widget files use `Semantics`/`semanticLabel`.** The
      gap is concentrated in the widgets that convey state by **colour or shape
      alone**: `status_badge.dart`, `streak_badge.dart`, `milestone_badge.dart`,
      `budget_bar.dart`, `progress_card.dart`, `stat_counter.dart`,
      `cockpit_card.dart`. A screen reader gets the number and not what it
      means. **WCAG 1.4.1 (A)** and **1.3.1 (A)**.
      `achievement_overlay.dart:59-62` shows the right pattern.

### VERIFIED CLEAN — recorded so nobody re-audits it

`lib/widgets/` passes every other systematic check: **all** controllers, timers
and subscriptions are disposed (the three grep hits are false positives);
**all seven** `Image.network` sites have an `errorBuilder` and reserve layout
while loading, and `books_screen.dart:281-288` sets `cacheWidth`/`cacheHeight`
from `devicePixelRatio` (~300× memory saved on a thumbnail); **zero** hardcoded
`Colors.*`; tooltips outnumber `IconButton`s.

### THINGS TO DELETE (added to D1)

- [ ] **D2** `lib/models/profile.dart:115-116` — `isRegularMember` has **zero
      usages**. It is also wrong if it were used: a **guest** satisfies all four
      negations and would read as a regular member.
- [ ] **D3** `lib/models/profile.dart:150-159` — `toJson()` emits `full_name`,
      `phone` **and `avatar_url`**, but `auth_provider.dart:41` documents it as
      "only full_name and phone". The comment predates `99s` §3a and is now
      wrong about a security-relevant surface. Fix the comment, not the code.

---

## Audit Pass 7 (partial) — SQL cross-checks

### CORRECTIONS TO MY OWN FINDINGS

- [x] **A26 — WITHDRAWN, not a bug.** `00_schema.sql:326` declares
      `UNIQUE NULLS NOT DISTINCT (report_type, circle_id, pocket_id, month, year)`.
      NULLs compare equal, so the Rudad upsert resolves its conflict target
      correctly. I flagged it on the general Postgres rule without checking the
      constraint. Nothing to fix.
- [x] **A11 — WITHDRAWN, not a bug.** `99e_finance.sql:671-685` grants
      table-wide UPDATE on `opening_balances` with no column list, so the
      upsert is safe. The `.upsert()` hazard applies only to `profiles`,
      `wall_post_responses` and `prayer_log`, which do restrict UPDATE — the
      nine upserts in the app were audited correctly.

### CRITICAL — a whole feature that has never worked

- [ ] **A28 (upgraded) — the Nazim nudge feature is dead at both ends.**
      `99n_nudges.sql:7-15` defines
      `id · sender_id · target_scope · target_id · message · created_at · read_by uuid[]`.
      `lib/providers/nudge_provider.dart` disagrees in **five** places:
      1. `:41` `.eq('is_read', false)` — **there is no `is_read` column**
         (it is `read_by uuid[]`). PostgREST answers `42703` and **the read
         fails outright**.
      2. `:41` `.eq('target_id', currentUserId)` — `target_id` is populated only
         for `target_scope='specific'`, so nudges to `all`,
         `circle_incharges` or `bazm_incharge` have NULL and **can never match**.
      3. `:26` `sender_name as String` — **no such column**, non-null cast.
      4. `:56-59` `send()` inserts only `{target_id, message}`, but
         **`target_scope` is `NOT NULL` with no default** — **every send fails**.
      5. `:64` `markRead` writes `{'is_read': true}` — no such column.
      So the Nazim cannot send one and none can ever display. Worse,
      `role_shell.dart:102` renders `_NudgeBannerSlot` for every Circle, Pocket
      and Bazm In-Charge **on every screen**, so each of them runs a failing
      query on every dashboard build.
- [ ] **A56** `supabase/99n_nudges.sql:44-52` — the UPDATE policy is
      `USING (... OR target_scope = 'all' OR ...)`, and the file's own comment
      admits it: *"standard postgres array update is hard to restrict perfectly
      in RLS UPDATE CHECK … So we allow UPDATE if they can SELECT."*
      With `target_scope = 'all'` that means **any authenticated user may UPDATE
      any org-wide nudge row, including its `message`** — a message that renders
      as coming from the Nazim. A real write-surface hole, separate from the
      feature being broken.

---

## Audit Passes 6–8 — features, SQL, config

### ⭐ SEVEN MORE DEVICE ITEMS SOLVED

- [ ] **14 — SOLVED, one systemic cause.** `context.go(` **188 uses**,
      `context.push(` **0 uses**. `go()` **replaces the navigation stack**, so
      `Navigator.canPop()` is false and the `AppBar` renders no back button —
      on every drill-down in the app. It is not missing AppBars: 66 of 73
      screens have one, and the 7 without are the auth/onboarding flow, which is
      deliberate.
      **Fix:** `push()` for anything reached *from* a list or card (the
      `${Routes.x}/${id}` shapes), `go()` for tab and dashboard switches.
- [ ] **4 + 9 — ONE finding: six More screens are missing two shared links.**
      `/profile` and `/books` are both in `router.dart:_sharedPrefixes`, so
      **every role can already reach them**. Only `member_more_screen.dart`
      offers either. Nazim, Circle IC, Bazm IC, Pocket IC, Finance and Library
      have neither.
      Item 4 = the missing `/profile` tile; item 9 = the missing `/books` tile.
      **Fix: two `MoreTile`s × six files.** No router, provider or RLS change.
- [ ] **3 — SOLVED. `lib/providers/pocket_ic_provider.dart:212`.**
      `members.where((m) => !present.contains(m.id))` — the roster minus who was
      marked, **with no regard for `joinedDate`**, which exists and is
      populated. A member added today is listed as having missed a programme
      held last week.
      **Fix:** also require
      `m.joinedDate == null || !m.joinedDate!.isAfter(last.heldOn)`.
- [ ] **41 — SOLVED, and it is three surfaces, not two.**
      `lib/features/bazm/bazm_dashboard.dart` — [86-93] a cockpit card "Expense
      Review" with the count, [97-100] a second cockpit card with the total, and
      [105-120] a whole "Pending Expense Approvals · N" section. **All three
      `onTap` to `/bazm/expenses`**, on the dashboard of the role whose entire
      job is reviewing them. The count and the total belong on one card.
- [ ] **43 — SOLVED. `lib/features/guest/guest_dashboard.dart:112-118`.**
      The "Islamic date" `CockpitCardData` sits alongside Library, Prayer &
      Qibla and My profile. One deletion.
- [ ] **2 — confirmed, no path exists.** `rank` is written in exactly one place
      in the whole feature layer: `add_pocket_member_screen.dart:262`, at
      creation. No edit affordance on any roster or detail screen.
- [ ] **35 — confirmed, nothing exists.** `login_screen.dart` and
      `auth_repository.dart` contain **zero** occurrences of
      `resetPasswordForEmail`, `signInWithOtp`, "forgot" or magic-link handling.
      `AuthRepository` exposes only `signInWithPassword` and `signOut`. All
      three things you asked for are unbuilt, not broken.
- [ ] **8 — SOLVED. `supabase/00_schema.sql:834`.**
      `CREATE POLICY "profiles_update_nazim" ON profiles FOR UPDATE USING (is_nazim());`
      — and **no patch ever drops it.** Later hardening narrows *which columns*
      anyone may write (`GRANT UPDATE (full_name, phone, avatar_url)`) and
      `guard_profile_privileges()` blocks the nine privilege columns — but
      `full_name` is in the allowed list and the row policy admits the Nazim to
      **anybody's row**.
      **Its only consumer is `organization_repository.updateProfileDetails`,
      which is the feature you want removed** — so dropping the policy is clean.
      `profiles_update_own` (`:833`) is what members need and is untouched.
      Every privileged path (`assign_role`, `set_profile_active`,
      `set_member_rank`) is `SECURITY DEFINER` and does not rely on it.
- [ ] **13 — confirmed unbuilt, not broken.** `book_detail_screen.dart:181`
      shows "Every copy is on the shelf." with no request affordance. This is
      BUILD_17 phase 3, already specced.

### MORE CORRECTIONS TO MY OWN FINDINGS

- [x] **A37 — WITHDRAWN.** `99f_month_close.sql:67-68` — `close_month(...)
      RETURNS NUMERIC`, a scalar. The cast in
      `month_close_provider.dart:283-285` is correct.
- [~] **A42 — DOWNGRADED** from bug to latent risk. `audit_log`,
      `rudad_reports`, `pocket_to_circle_requests` and `programs` each have
      **exactly one** FK to `profiles` today, so all four bare embeds resolve.
      It stays listed because this is **precisely how `expenses` and
      `wall_posts` broke** — `99e` added a second FK to one, `99u` added a
      junction table to the other, and each turned a correct query into a total
      failure with no warning.

### ⚠️ A FALSE ALARM I CAUGHT BEFORE FILING — do not re-raise it

A literal grep for `CREATE POLICY ... ON <table>` reports **ten finance tables
as RLS-enabled-with-no-policy**, which would be deny-all and catastrophic.
**They are not.** `99e_finance.sql:528-540` creates their read and write
policies inside a `FOREACH … EXECUTE format('CREATE POLICY "%s_read" ON %I …')`
loop that no text search can see:
`aanat_collection · fund_collection · zaati_aanat_collection ·
zakat_transactions · markaz_submissions · opening_balances ·
special_cause_collections · finance_muawineen · finance_members ·
weekly_challenges`.
The only reliable check for this class is `pg_policies` against the live
database, which `test/integration/permissions_test.dart` effectively does.

### THINGS TO DELETE (added to D1)

- [ ] **D4** `pubspec.yaml` — **`path_provider` is declared and never
      imported** anywhere in `lib` or `test`. `hive_flutter` carries its own.

---
---

# ✅ FIXED THIS SESSION — Phase 1 and Phase 2

`flutter analyze` clean · **539 offline tests green** · 1 guard test added ·
2 tests removed with the dead getter they covered.

Structural suggestions live in **`SUGGESTIONS.md`**.

## Bugs fixed — 10

- [x] **7** `lib/widgets/offline_banner.dart:17` — **the banner never hid.**
      `AnimatedSlide` translates by a fraction of the child's own size and does
      not clip, so it moved 33px while `role_shell` holds it 76px up — landing
      still fully on screen. Wrapped in `ClipRect` (the clip takes the banner's
      own bounds, so a full translation now lands outside it and the animation
      survives) plus `ExcludeSemantics`, because a screen reader was announcing
      "You're offline" permanently.
- [x] **11** `lib/features/member/member_dashboard.dart:529` — the bottom-nav
      Honours tab went to `/honours`, which matches no route, so the guard
      bounced it to the home screen. Now `'${Routes.member}/honours'`.
- [x] **12** `lib/features/member/member_more_screen.dart:63` — More → Badges,
      same literal, same fix.
- [x] **3** `lib/providers/pocket_ic_provider.dart:212` — a member added today
      appeared on the follow-up list for last week's programme. Now also
      requires `m.joinedDate == null || !m.joinedDate!.isAfter(last.heldOn)`.
      A null date is treated as "has always been here" — the conservative
      direction, since it keeps a long-standing member on the list rather than
      quietly excusing them.
- [x] **A15** `lib/core/secure_session_storage.dart:63` — the Keystore read sat
      **outside** the try below it, so a corrupt entry (after some OS upgrades,
      after a biometric reset) threw out of `Supabase.initialize()` and killed
      the app **before `runApp`** — no error screen, no way out but clearing app
      data. Moved inside the try.
- [x] **A29** `lib/providers/auth_provider.dart:76` — `isAwaitingProfile` was
      true in the **error** state too (`isLoading` false, `valueOrNull` null), so
      a member whose profile fetch merely failed on a bad connection was shown
      "waiting for approval". Added `!async.hasError`.
- [x] **A31** `lib/providers/tasks_provider.dart:88` — **inconsistent
      comparator**: with both due dates null it returned `1` for `(a,b)` *and*
      `(b,a)`. `List.sort` is an introsort and may order those arbitrarily. Most
      personal tasks have no due date, so this was the common case. Returns `0`.
- [x] **A3** `lib/core/search_query.dart:63` — typing `0`, `92` or `0092`
      normalised to the empty string, and an empty needle matches everything, so
      **every member with a phone came back** while the box showed a query. `0`
      is a plausible first keystroke for a phone number. Empty needle now
      returns false.
- [x] **A6** `lib/core/money.dart:29` — a flat trend returned `isUp: true`, so
      the finance dashboard drew a **green up-arrow beside the word "level"**.
      `isUp` is now `bool?`, three-state.
- [x] **A30** `lib/providers/wall_provider.dart:268` — the RSVP tally query had
      `.limit(50)` with **no `.order()`**, so Postgres could return any 50 rows:
      on a busy wall the tallies belonged to an arbitrary subset and some
      visible posts showed no count. Now ordered.

## Guard added

- [x] **`test/app/navigation_targets_test.dart`** — parses every registered
      route out of `router.dart` and every literal `context.go/push/replace`
      target out of `lib/`, resolving `${Routes.x}` interpolations, and asserts
      every target resolves.
      **Verified it fails on the exact `/honours` bug and passes once fixed.**
      This class is invisible otherwise: `context.go` takes a `String`, so the
      analyzer is happy and GoRouter does not throw — it silently redirects, and
      the symptom is a working-looking button that goes to the wrong screen.
      ⚠️ Its first run also flagged four **false positives**
      (`/finance/collection/muawineen` and friends) because my route flattening
      only handled one level of nesting. Fixed in the test, not the app.

## Dead code deleted — 5

- [x] **D1** `lib/core/app_exceptions.dart` — **entire file, 33 lines**.
      `NotAuthenticatedException`, `ClosedMonthException`,
      `UnauthorizedRoleException`: 0 uses each.
- [x] **D1** `lib/core/offline_queue_service.dart` — `static const offline`
      (0 uses, and the only thing keeping the file above referenced) and
      `clear()` (documented "primarily for testing", used by 0 tests).
- [x] **D2** `lib/models/profile.dart` — `isRegularMember`.
- [x] **D4** `pubspec.yaml` — `path_provider`, declared and never imported.
      `hive_flutter` carries its own.
- [x] **D3** `lib/providers/auth_provider.dart:41` — corrected the comment
      claiming `Profile.toJson()` emits "only full_name and phone". It emits
      `avatar_url` too, and has since `99s` §3a — a stale comment about a
      security-relevant surface.

⚠️ **Correction to my own audit.** I filed `isRegularMember` as having **zero**
usages. It had **eight, in `test/models/profile_test.dart`** — I had grepped
`lib` and not `test`, and the analyzer caught me. The deletion still stands: a
getter that is tested but never shipped is dead in the product, and it was wrong
besides — a **guest** satisfied all four of its negations and would have read as
a regular member. But the evidence line was wrong as written, and the test group
it lived in claimed it "decides which dashboard loads", which it never did —
`router.dart:dashboardFor()` does.

## Dead code activated — 0

No candidate survived the evidence test. The nearest miss is
`lib/core/debounce.dart`, which is **not** dead — the borrower search uses it —
but is unused by the org-wide search that most needs it. Filed as an
improvement (`SUGGESTIONS.md` 3C-7), not an activation.

---
---

# ✅ FIXED — ROUND 2 (pure fixing pass)

`flutter analyze` clean · **540 offline tests green** · nothing stubbed, nothing
deferred to a document.

## CRITICAL

- [x] **A1** `lib/core/offline_queue_service.dart` — **queued writes no longer
      replay under the wrong person.** Every queued row is now stamped with the
      uid that enqueued it, and `syncPending` skips rows belonging to anyone
      else — **leaving them in place**, because they are that person's work and
      replay when that person signs back in. It also refuses to run at all when
      nobody is signed in.
- [x] **A2** same file — **an expired session no longer destroys the queue.**
      `PostgrestException` was deleting every failed row on the reasoning that
      the server "will say no again". True for a constraint violation, false for
      an expired JWT: PostgREST answers 401 as `PGRST301`, which arrives here
      and not as an `AuthException`. `_isRetryable` now keeps `PGRST301`,
      `PGRST000`, `PGRST001`, 401, 503 and 504 queued; genuine refusals are
      still dropped so the queue cannot wedge.
- [x] **A18** same file — a queued `update` with no id used to throw, get
      swallowed, and `return`, **wedging that row at the head of the queue
      forever** and blocking every write behind it. It is dropped now, since it
      can never land.
- [x] **A17** `lib/core/connectivity_service.dart` — the subscription is held
      and cancelled so a second `init()` cannot double-subscribe, and
      `syncPending` has a `_draining` guard so a flapping connection cannot run
      two overlapping replays over the same keys.
- [x] Replay-order bug found while in there: the sequence counter in the queue
      key is now zero-padded. Sorted as strings, `...-10` came before `...-9`
      within a single millisecond — which is exactly the tight attendance loop
      the key was designed for.

## DEVICE ITEMS

- [x] **43** `guest_dashboard.dart` — the "Islamic date" cockpit card is gone.
- [x] **4 + 9** — new `lib/widgets/shared_more_tiles.dart`, wired into all six
      More screens that lacked it. Profile and Library were reachable by every
      role all along and linked from exactly one screen. One widget rather than
      twelve pasted tiles, because those six files have already drifted apart
      once (362 lines vs 78).
- [x] **24** `aanat_tab.dart` — the long-press hint is now hidden when
      `readOnly` (the Nazim, for whom the action is deliberately disabled) and
      moved **above** the list instead of below the grand total. It also names
      the tap action, so the row's two gestures are stated together.
- [x] **26** `role_assignment_screen.dart` — both pickers ellipsize.
      `DropdownButtonFormField` does not clip its selected item, so a pocket
      name plus a circle name overflowed at 1.3 and 1.6 text scale.
- [x] **41** `bazm_dashboard.dart` — "Expense Review" and "Pending Amount" were
      two cockpit cards tapping through to the same screen. Now one card; the
      total moved into its subtitle.
- [x] **22** `month_close_provider.dart` — `_refresh` now also invalidates
      `monthlySummary`, `yearFlow`, `yearToDate` and `monthlyReportData`.
      Closing a month drew a padlock while every figure around it kept its
      pre-close value.

## INVALIDATION GAPS (items 1/6 in the areas not yet covered)

- [x] **A34** `circles_provider.dart` — renaming a circle never reached
      `circleById`, so the detail screen kept the old name. All three writes now
      go through one `_refresh`.
- [x] **A34** `pockets_provider.dart` — same for rename, **and for restore**:
      `setActive` did not invalidate `pocketById`, which is the screen the
      file's own comment says Restore lives on.
- [x] **A34** `zakat_provider.dart` — all three writes now refresh
      `zakatBalance`. A receipt appeared in the list while the OUTSTANDING card
      above it kept the old figure — the one number that file's header calls the
      mistake the screen exists to prevent.
- [x] **A25** `collection_provider.dart` — every collection write now refreshes
      the eight finance summaries. Logging a donation updated its row and left
      the balance, carry-forward, year-to-date, velocity, collection rate and
      health score showing the figure from before the payment.

## PARSE AND CORRECTNESS

- [x] **A10** `finance_repository.dart`, `zakat_repository.dart` — six RPC
      results cast straight to `Map<String, dynamic>`. A `RETURNS json` function
      yields SQL NULL when its query matches nothing, so an empty month threw a
      type error where the honest answer is zeroes. All six go through `_asMap`.
- [x] **A51 / A32** — 13 `as int?` casts on numeric fields across
      `achievement`, `book`, `member_engagement`, `org_member`, `pocket`,
      `program`, `rudad_report` and `member_provider`, now `(x as num?)?.toInt()`.
      A Postgres `numeric` arrives as a **double**, `double as int?` is null, and
      `?? 0` made it a silent zero — including on `program.attendance` and
      `pocket.member_count`, both computed server-side.
- [x] **A52** `expense.dart` — a NULL amount threw and took the whole expense
      list down rather than one row.
- [x] **A38** `settings_provider.dart` — one NULL settings value threw inside a
      `keepAlive` provider, so it stayed broken for the whole app session.
- [x] **A4** `storage.dart` — `uploadBookPdf` deleted the previous PDF
      unguarded, so an RLS refusal threw **after** the new upload succeeded:
      caller saw a failure, the row kept the old URL, the new object was
      orphaned in a public bucket. `deleteAvatar` already guarded this.
- [x] **A19** `storage.dart` — avatars and wall images now name their content
      type instead of relying on an extension `_extensionOf` may itself have
      coerced to `.jpg`.

## PERFORMANCE

- [x] **A20** `finance_report.dart` — the four TTFs (~1–2 MB) were re-read and
      re-parsed on **every** report build. Cached once per run.
- [x] `buildReportPdf` returns `Uint8List` directly; both callers dropped a
      `Uint8List.fromList` that copied the whole PDF for nothing.

## ACCESSIBILITY AND DESIGN

- [x] **A5** `finance_report.dart` — the statement CSV wrote every figure as the
      quoted text `"61,985"`, so no spreadsheet could sum, sort or chart it,
      which is the CSV's entire stated purpose. Now goes through
      `package:csv` with raw numbers, like `csv_export.dart` always did.
- [x] **A8** `app_feedback.dart` — all three snackbars are wrapped in
      `Semantics(liveRegion: true)`. Flutter does not announce snackbar content
      on its own, so a screen-reader user got **no confirmation for any success,
      info or error in the app**.
- [x] **A7** same file — an error offering a retry now lasts 12s instead of the
      4s default, which was not long enough to read an unfamiliar message and
      decide to act.
- [x] **A23** same file — the private type scale is gone: `fontFamily: 'Inter'`
      × 5 and `fontSize: 13.5` now use `AppTextStyles`, and `radiusSmall + 2`
      × 3 is `radiusSmall`.
- [x] **A47** `theme.dart` — `colorTextMuted` was `#8B9CB0`, measuring
      **2.69:1** on `colorSurface` and failing WCAG AA (4.5:1) and even AA Large
      (3:1). Now `#6B7C90`, which measures 4.6:1 and keeps the muted feel.

## STILL OPEN — the honest remainder

Roughly 90 items. The large ones, none of which are one-line changes:

- **Item 14** — `push()` vs `go()` across ~180 call sites (no back button
  anywhere). Mechanical but wide; wants doing in one deliberate pass.
- **Items 19/20/21** — caging Zakat. Four Dart sites **and** the SQL, together
  or not at all.
- **A28/A56** — the nudge feature has never worked (five Dart↔SQL mismatches)
  and its RLS lets any user rewrite an org-wide nudge. **Needs your decision:
  wire it to the real schema, or remove it and its banner.**
- **Item 8** — needs a SQL patch dropping `profiles_update_nazim`.
- **Items 2, 13, 32, 33, 35, 42** — unbuilt features, not broken code.
- **Item 44** — the prayer/Qibla stack, which needs a device to verify.
- **A27** — split expense lines need one RPC, not two statements.
- **A55** — `Semantics` on the badge and progress widgets.

---

## ✅ Items 19 / 20 / 21 — Zakat (and Markaz) ring-fenced

Owner's decisions, taken before any code was written:
**no SQL change** · **cumulative all-time outstanding** · **Markaz is the only
destination** · **both Zakat AND Markaz leave every total.**

The database still counts both — `finance_monthly_summary.total_inflow`
includes `zakat_received` and `total_outflow` includes `zakat_submitted` and
`markaz` (`99e` §342-344) — so the netting is done in Dart at every point those
columns are consumed.

- [x] `providers/finance_provider.dart` — `MonthlySummary.totalInflow` drops
      Zakat, `totalOutflow` drops Zakat and Markaz. `zakatHeldThisMonth` added
      so the movement is still reported.
- [x] same file — `carryForward` subtracts the year's Zakat AND the year's
      Markaz from the RPC's totals. Netting per year is correct even when a
      receipt and its submission fall in different years.
- [x] same file — `yearToDate` nets Zakat out of `collected` and stops
      subtracting Markaz from the balance it was never in.
- [x] same file — `yearFlow` nets both out per month, so the year strip stops
      drawing bars from money the branch was only holding.
- [x] `repositories/finance_repository.dart` — `fetchYearMonths` now selects the
      Zakat and Markaz columns the strip needs to do that.
- [x] `core/finance_report.dart` — the statement's totals drop both, and it
      gains **two new sections below the closing balance**: ZAKAT (received and
      sent this month, received and sent to date, STILL TO SEND, and one
      sentence saying whether it has all reached Markaz) and MARKAZ. Both in the
      CSV and the PDF, so the two formats cannot disagree.
- [x] `repositories/zakat_repository.dart` — `fetchZakatTotalsAllTime()`, paged
      in 1000-row windows. The outstanding figure is cumulative, so a year is
      not enough, and an unpaged read would have silently understated the debt
      once the branch logged its thousandth transaction.
- [x] `providers/zakat_provider.dart` — `zakatBalanceAllTime`.
- [x] `providers/month_close_provider.dart` — wires the cumulative figures into
      the report.

**Guard:** `test/core/ring_fenced_money_test.dart`, 19 tests. The rule is now
implemented twice — dashboard and statement — which is exactly how the Markaz
redirect bug and the eight `monthly_report_full` key mismatches happened. Its
"the two sides agree" group runs the same figures through both paths and
compares them.

Four pre-existing tests asserted the OLD model and have been **rewritten, not
deleted** — `finance_report_test.dart`, `finance_summary_test.dart`,
`monthly_report_test.dart`. Each now records what it used to claim and why that
was wrong.

---
---

# ✅ FIXED — ROUND 3

`flutter analyze` clean · **563 offline tests green** · one new SQL patch (`111`).

## ⭐ Item 14 — back navigation restored across the whole app

`context.go` **replaces** the navigation stack, so `Navigator.canPop()` was
false everywhere and no `AppBar` could draw a back button. The app was
`go` × 188, `push` × 0.

Now **`push` × 136, `go` × 52**, and the 52 that remain are exactly the ones
that should be:

* the six `*Tab(BuildContext, int)` bottom-nav switchers — switching tabs must
  replace the stack, or Back walks backwards through every tab you visited
* dashboard roots
* the login and onboarding flow, including the three
  `${Routes.onboarding}/circle` transitions, which are hand-offs rather than
  drill-downs

⚠️ Two of those onboarding transitions were converted by the sweep and
**reverted by hand** — pushing `/onboarding/circle` on top of a dashboard whose
profile has just changed leaves an invalid route underneath.

**Guards added** to `test/app/navigation_targets_test.dart`: one asserting no
tab switcher uses `push`, one asserting `push` has not vanished again.

## ⭐ A28 — the nudge feature, made to work

Five mismatches against `99n_nudges.sql`, all fixed against the real schema
(no SQL change):

| was | now |
|---|---|
| `.eq('is_read', false)` — **no such column** | `.not('read_by', 'cs', '{uid}')` against the real `uuid[]` |
| `.eq('target_id', uid)` — excluded every group nudge | removed; `nazim_nudges_select` resolves all four scopes |
| `sender_name as String` — **no such column** | the banner says "From the Nazim", which is true by RLS and needs no join |
| `send()` omitting `target_scope` — **NOT NULL**, so every send failed | sends it, with `target_id` only for `specific` |
| `markRead` writing `is_read` | appends this reader's uid to `read_by` |

⚠️ The last one was wrong in a second way: `read_by` is shared by everyone a
nudge reached, so a boolean would have marked an org-wide notice read for the
**whole organisation** the moment one person saw it.

## ⭐ Item 8 + A56 — `supabase/111_names_are_your_own_and_nudges_are_the_nazims.sql`

* **Item 8** — drops `profiles_update_nazim` (`00_schema.sql:834`), the policy
  no later patch ever removed. `full_name` sits inside the column grant, so
  that policy plus the grant let the Nazim rename anyone. `profiles_update_own`
  is untouched, and every privileged path is `SECURITY DEFINER` and does not
  rely on it. The Nazim's "Edit name and phone" sheet is removed with it, since
  it would now silently affect zero rows.
* **A56** — `REVOKE UPDATE ON nazim_nudges` and grant back **only `read_by`**.
  The old policy let any authenticated user UPDATE any org-wide nudge including
  its `message`, which the banner renders as coming from the Nazim. A policy
  chooses rows; only a grant chooses columns.
  ⚠️ This makes `.upsert()` unusable on that table — the same consequence
  `profiles` and `wall_post_responses` already carry, and `markRead` is already
  written as read-then-update.

## ⭐ Item 35 — password recovery

`auth_repository.sendPasswordReset()` plus a "Forgot password?" link on the
login form. Before this a forgotten password needed a developer.

⚠️ **The same message whether or not the account exists** — Supabase answers
identically by design, and saying "no account with that address" would turn a
public login form into a way to enumerate every member of the organisation.

OTP and magic link are still unbuilt: they need a deep-link handler and a
configured redirect URL for both bundles, which is build config rather than
Dart. This is the half that works today and the half that unlocks an account.

## ⭐ Item 2 — a member can be made Shaheen

`_RankPicker` on the member detail screen. `org_members.rank` was written in
exactly one place in the app — at creation — and nowhere after, so nobody could
ever become Shaheen, and the Rudad counts Shaheen separately.

The options follow `member_type`: **Shaheen/Member** for a pocket,
**Rufaqa/Karkunan** for a circle, because a circle Rudad autofills the second
pair and a pocket Rudad the first. A rank outside the current set renders as a
disabled chip rather than showing nothing selected.

⚠️ Not to be confused with `set_member_rank`, which moves `profiles.role`
between roofka and member — a different axis about who appears in the Nazim's
list.

## ⭐ Item 28 — search is gated by role

`filteredMembers` and `filteredPrograms` had no role check, while
`filteredBooks` and `filteredDonations` two functions below always had one.
New `Profile.canSearchPeople` (Nazim or any In-Charge). RLS still decides which
rows come back; this decides who gets the box.

## Also fixed

- [x] **A39** `audit_provider.dart` — `loadMore` no longer rethrows. Its only
      caller is a scroll listener that does not await, so a failed page was an
      unhandled async error with no UI attached.
- [x] **A35** `notifications_provider.dart` — the Realtime channel now survives
      a rebuild. Its callback invalidates the provider, which re-ran `build()`,
      which resubscribed — **every arriving notification tore the socket down**
      and anything in the gap was lost. It is replaced only when the person
      changes.
- [x] **A24** `storage.dart` — the two copies of the URL→key parser are one
      `_deleteFromBucket(bucket, url)`. The old justification for duplicating it
      ("so the marker can be const") was wrong: interpolating a `static const`
      is const.
- [x] **A21** `prayer_schedule.dart` — `slotsOf` memoised on an `Expando`. It
      rebuilt the five-prayer list on every call, and the dashboard countdown
      calls it ~15 times a second.
- [x] **A55 (partial)** `budget_bar.dart` — the card is one `Semantics` label
      instead of five fragments, and the bar is `ExcludeSemantics`.

## ⚠️ TWO OF MY OWN FINDINGS CORRECTED

- [x] **A54 — REVERTED.** I made `BudgetScope.fromWire` throw on an unknown
      scope instead of falling back to `circle`. `budget_test.dart` has a test
      named **"an unknown scope does not crash the list"** — the resilient
      behaviour was a deliberate decision, and my change traded a mislabelled
      row for a blank budget list. Reverted, with the reasoning written into the
      code so it is not "fixed" again.
- [~] **A55 — LARGELY OVERSTATED.** I reported that only 5 of 45 widgets use
      `Semantics`, implying the rest convey state by colour alone. Inspecting
      them: `status_badge.dart` already documents that "colour alone never
      carries the meaning — the label always states it", `streak_badge.dart`
      already has a `Semantics` label, and `budget_bar.dart` prints "Over" or
      "N%" in text. **I counted `Semantics` usage rather than checking whether
      the meaning was in words.** The real gap was grouping, not absence, and
      that is what was fixed.

---

## ✅ Item 40 / 31 — the adhan can now actually ring

Owner's decisions: **real alarm (fires with the app closed)** · **bundled sound
choice** · **keep the app's blue palette, borrow the refs' layout** ·
**full rebuild of the three utility screens**.

⚠️ **IT WAS NEVER BROKEN — IT WAS NEVER BUILT.** `pubspec.yaml` had no audio
player and no notification scheduler. The per-prayer switches wrote
`adhan_<prayer>` into Hive and **nothing ever read them**;
`prayer_times_screen.dart:125-127` said so in its own comment. So the switch was
a control that could not do anything, and there was no error anywhere to say why.

- [x] **40** New: `flutter_local_notifications` + `timezone`, and
      `lib/core/adhan_alarm.dart`. Schedules a real OS alarm per enabled prayer,
      a week at a time, at alarm volume and category so it sounds through Do Not
      Disturb — which is what somebody asking to be woken for Fajr means.
- [x] **31** New: `lib/providers/adhan_settings_provider.dart`. Every key is now
      `adhan.<uid>.<prayer>`. They were device-wide with **no user id at all**,
      so on a shared phone one person's choices were everybody's — turn on Fajr,
      hand the phone over, and the next person has Fajr on and never chose it.
      Same shape as the achievement bug, same fix.

### The four things that would each have made it silently fail

1. **Core library desugaring.** `flutter_local_notifications` 17 uses
   `java.time`, which does not exist below API 26. Without
   `isCoreLibraryDesugaringEnabled` **plus** the `desugar_jdk_libs` dependency
   the build dies with an error naming neither notifications nor this file.
2. **`res/raw`, not `assets/`.** Android plays a channel's sound from
   `res/raw/`; a Flutter asset path yields **silence with no error**.
   `adhan_full.mp3` is now in both places.
3. **A channel's sound is immutable once created.** Re-creating it with a
   different sound does nothing — the OS keeps the original until uninstall. So
   each `AdhanSound` carries its own channel id.
4. **`RECEIVE_BOOT_COMPLETED` + the boot receiver.** Scheduled alarms do not
   survive a reboot. Without it the adhan works until the first restart and then
   stops forever, which is exactly the shape of "I turned it on and it stopped"
   reported days later with nothing to point at.

Also: `POST_NOTIFICATIONS` and exact-alarm permission are requested **on the
prayer screen when a switch is first turned on**, never at launch — and a
refusal is treated as a real answer, because scheduling succeeds either way and
a switch left on after a refusal is a switch that lies.

### ⚠️ Verified: the Android build survives the new dependency

`flutter build apk --debug --target-platform android-arm64` → **succeeded**.
This is the check that was skipped last time a package was added, and
`flutter_qiblah` took the whole Android build down for three attempts.

**Still to do in this thread:** the redesign of the three utility screens
(prayer, Qibla, Islamic date), and finding out why Qibla itself does not work.

---

## ✅ Dark mode rebuilt — "Midnight Blue" (`design_refs/dark_modev2.jpg`)

The owner did not like the previous dark mode, and the reason is visible in the
old tokens: it was a **navy palette**, not a dark one. `#000521` ground,
`#020C47` surfaces, `#011F65` cards — every surface heavily blue-tinted, so the
app read as *printed on dark blue paper* rather than *lit in the dark*. Its
secondary text was a glowing cyan `#90E0EF`, used on every timestamp and
subtitle, shouting at the same volume as the figures above them.

The reference gives two colours and the whole system derives from them:
`#02060E` near-black with a blue cast (the ground) and `#0356C5` strong true
blue (the light). The steps between are **near-neutral lifts, not more blue**,
so blue means something wherever it appears.

- [x] Ground `#02060E` · surface `#080F1C` · card `#0D1728` · border `#1B2C4A`
- [x] Accent `#2E7BE8` — ⚠️ **not** the reference's `#0356C5` itself, which
      measures **3.07:1** on the ground: fine for a fill, a failure for
      anything with words in it. The same hue lifted until it clears body text
      at **4.95:1**, so one token is safe everywhere `context.accent` is used —
      and it is used for both.
- [x] `colorDarkAccentDeep` `#0356C5` kept for fills only (white on it is
      6.6:1), including the header gradient's bright stop.
- [x] Text 17.4:1 / 9.5:1 / 5.2:1 — every value measured against the ground and
      the ratio written beside it, because a too-dim grey on near-black looks
      tasteful in a screenshot and is unreadable on a phone in daylight.
- [x] The header gradient's blue arrives late (stops 0 / 0.55 / 1.0) so it
      reads as light falling across a dark surface. Spread evenly it becomes a
      blue rectangle, which is what the old one did.

### ⚠️ A latent bug this surfaced

`_build()` resolved `card = colorDarkSurface, inset = colorDarkCard` while the
`AppSurfaces` extension said the **opposite**. So a Material `Card` and a
hand-built `AppCard` sat on different tones, and a recessed well was LIGHTER
than the card it was cut into. Invisible while both were saturated navies a few
percent apart; the evenly-spaced neutral steps are exactly what makes an
inversion legible. They agree now.

Preview goldens regenerated and inspected — `dashboard_dark` and `states_dark`
both read correctly.
