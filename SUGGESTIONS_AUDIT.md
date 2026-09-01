# SUGGESTIONS_AUDIT.md — what is left of the plan

Audit of `SUGGESTIONS.md` against the code as it stands, 30 Aug 2026.
Companion to `BUG.md` (tracker) and `AUDIT.md` (forensic pass).

Every line below was checked against the source, not against memory. Where a
claim in `SUGGESTIONS.md` is no longer true, the current measurement is given.

---

## ✅ CLOSED SINCE THIS AUDIT WAS WRITTEN

**S8.1 — colour tokens.** ⚠️ **Its premise was false.** All six "alias groups"
were already independent `const` declarations, not reference aliases, and two
had been separated by the dark-mode rebuild. Measuring call sites found the
real problem instead: `colorPositive` and `colorEmber` had **zero usages**
(deleted), and `colorNavy` — a background token — was colouring **text in 12
places**, which is invisible on a dark themed surface. All 12 moved to
`context.textPrimary`. `test/theme_test.dart` now fails on any
`copyWith(color: colorNavy|colorTextPrimary)`, with a documented-exceptions
list; it immediately caught a 13th in `offline_banner.dart`, whose ground is an
18% *wash* so the dark page showed through behind navy text.

**3D-2 — MoreScaffold.** Built, and all seven More screens converted. The line
count is flat (1,017 → 997 including the 119-line scaffold) because real
content was added in the same pass — the library's Requests and Stock tiles,
and the Nazim's Admin block. What went is the duplication, including the
copy-pasted nav-capsule comment that had its first line **duplicated in the
paste in three of the seven files** — the cheapest possible proof that one
structure was being maintained seven times.

**S3.3, second half — Daily / Admin.** Rare and hard-to-undo rows now render
last under their own `Admin` header: the Nazim's audit log and one-time Rudad
calibration, Finance's opening balance. The usage-sorting half was dropped on
purpose (see §4).

**3E — URL state. ⚠️ SKIPPED: its premise does not hold on the shipped
targets.** Every benefit it claims needs a URL someone can act on — "send the
Nazim a specific month", "link an org-wide search result", "a refresh drops you
on Aanat". **The app cannot receive a deep link.** The only `intent-filter` on
MainActivity is `MAIN`/`LAUNCHER`; the `VIEW`/`https` block in the manifest is
inside `<queries>`, which is outgoing `launchUrl` visibility under Android 11
package rules, not an incoming handler. No iOS `CFBundleURLTypes`, no
associated domains, no `app_links`. And mobile has no refresh to lose state to.
The prerequisite is deep-link plumbing; 3E is worth doing after that and not
before. It would also have cost something: the section says to write state with
`go()`, which replaces the whole stack — reintroducing item 14 on every filter
change. `replace()` is the right primitive when this is built.

**S8.2 — off-scale font sizes: 8 of 9 rounded.** Rule applied: nearest step on
the declared scale, **ties round down** — smaller text never overflows more, and
14.5 and 13.5 are both exactly between two rungs. 11.5→11, 12.5→13, 13.5→13,
14.5→14, across `theme.dart` (3), `app_card` (2), `daily_hadith_card`,
`prayer_times_widget`, `primary_button`.

⚠️ **`cockpit_card`'s 9.5 KEPT, documented.** It is not a rounding away from a
rung, it is *below the scale*: the nearest is 11, a 16% jump on a badge with
about eight characters to work with in a three-column tile. `3 due`, `142k`,
`12 held` fit at 9.5 and ellipsise at 11. The section's own escape hatch is to
adjust weight or spacing when a rounding looks wrong; here the size **is** the
constraint.

**S7.2 / A48 — `colorWarning` as text: one real instance, seven false alarms.**
Read each of the eight rather than counting them. Six are fills, borders or
icons **with a text label beside them**, which the section explicitly permits.
The real failure was the budget-extension row: `+PKR 4,000` — the figure the
Nazim is being asked to approve — in `#F59E0B` at **2.15:1**, the least legible
thing on the row. Now `context.textPrimary`; the warning is carried by the amber
card it sits in and by the `+`, neither of which needs the text colour.

**S7.4 — semantic labels: one real gap of seven.** ⚠️ I got this wrong in the
first audit by counting `Semantics` usage instead of reading the widgets, so
this time I read them. `streak_badge`, `milestone_badge` and `budget_bar` have
explicit labels. `status_badge` renders the word "Overdue" itself and
`progress_card` states its percentage in text inside the ring — **meaning
already in words beats a Semantics wrapper**, so both are correct as they are.
The gap was `cockpit_card`: four separate nodes read in layout order, so a
screen reader said the NUMBER before it said what the number was — "82,000 …
Collection … +12%". Now one node, label first, and still `button:` so the
navigating tiles remain distinguishable from the inert ones.

**S3.2 — dashboard reordering: still not built, still my recommendation.** The
one concrete instance (the Bazm dashboard's three expense surfaces) was already
collapsed as BUG.md item 41. The rest is effort L against a payoff that cannot
be judged until the app has daily use — and cards that reorder themselves have
the same problem as S3.3's usage-sorted tiles.

**S6.2 — report loading state: mostly already there, one real gap closed.** The
statement screen already shows a `ShimmerList` while `monthlyReportDataProvider`
resolves and already passes `isLoading` to its share button. The gap was the
**closed-month re-share rows** in Finance ▸ More: rebuilding a statement parses
fonts and lays out a PDF, and the row simply went inert (`onTap: null`) with no
indicator — a share sheet arriving several seconds after a tap that looked
ignored, which invites a second tap. The row being rebuilt now shows its own
spinner, scoped to that row rather than greying all of them.

⚠️ `loading.json` **still has no home and should probably be deleted.** The one
place S6.2 pointed at is better served by the shimmer already there, which shows
the SHAPE of what is coming; a spinner would be a downgrade.

**S3.1 — trend signals done, sparkline deliberately not.** The cockpit cards
showed a figure with no direction, and the badge slot was spending itself on the
word "Inflow" — already said by the label, the icon and the screen it opens. It
now carries the delta against last month, sourced from `yearFlow` (no new
query, and Zakat/Markaz already netted out on both sides). **Expenses inverts
the colour**: spending more than last month is not a win, and the same
green-for-up rule would have painted a rising outflow as good news on the one
screen where that matters. "level" is muted rather than `colorPositive`, which
is cyan and reads as approval.

The 6-bar sparkline is **not built**: `CockpitCard` has a fixed `mainAxisExtent`
with a `Spacer`, so a 24px bar row means growing the extent for every card on
every role's dashboard — and it would duplicate a subset of `/finance/charts`,
which already draws twelve months. The delta is the half that pays.

**3D-3 — Aanat grouping extracted.** As a plain function, not the family
provider the section proposes: it is a loop over a roster of tens, so
"stops recomputing on rebuild" buys nothing measurable, while a provider adds a
generated file and a layer of indirection. What the section actually wanted was
testable arithmetic, and `groupMuawineenByCircle` / `aanatGrandTotal` are that
with six tests — including that a **zero entry is a record** ("asked, nothing
came in") that stays in the roster and adds nothing to the money.

**S1.1 — splash, done.** The animation follows the owner's timings as written
(logo rise with `easeOutBack`, text slide, the dampened jiggle, the breath, the
fade) on **one** 2500ms controller read through `Interval`s — five controllers
would need five disposals and would drift out of step. Exit routing is the
`splashCompleteProvider` gate the spec asks for, so every routing decision stays
in `router.dart`. `keepAlive`, so it plays once per process rather than on every
return from a screen that dropped the last listener. The font warm-up now has a
home: `warmReportFonts()` runs inside the window, and swallows its own failure
because it is an optimisation, not a dependency.

⚠️ **It shipped broken for ten minutes and no test could see it.** `redirect`
reads the flag with `ref.read`, which does not subscribe — so finishing the
animation changed nothing GoRouter could observe and the app sat on the splash
forever, with a clean analyze and a green suite. `_ProfileRefresh` now listens
to it. `read` in the redirect is still right: a `watch` there rebuilds the whole
router and discards the navigation stack.

`test/app/splash_gate_test.dart` guards it — and the first two tests I wrote
**did not**: they assert the provider notifies, which Riverpod does on its own,
and they passed with the fix reverted. The third reads `router.dart` and asserts
the refresh listenable subscribes to everything the redirect branches on. That
one fails on exactly `splashCompleteProvider` when the fix is removed.

**S2.1 / S2.2 / S2.3 — Lottie placements, wired.** `LottiePlayer`
(`lib/widgets/lottie_player.dart`) captures what `success_animation.dart` had
already learned the hard way: both dimensions or the composition dictates the
other axis and overflows its parent; a `RepaintBoundary` or it drags whatever
it sits on into a repaint every frame; an `errorBuilder` or a missing JSON
costs a screen instead of a flourish.

- **S2.1 prayer success** — plays over the chip on the *confirmed write*, not
  the tap. The tick is optimistic now, so celebrating on tap would celebrate
  something that may still roll back. Ticking only; a flourish for *unticking*
  reads as mockery. `IgnorePointer`, so it never eats the next tap.
- **S2.2 sync** — the banner now **outlives the outage**. It used to slide away
  the instant the network returned, which is the exact moment the queued writes
  replay. `OfflineQueueService.syncing` is a `ValueNotifier` so the banner
  rebuilds; set in `finally`, because every `return` inside the drain loop is a
  stop that must still take it down.
- **S2.3 month-close lock** — controller-driven, because it is a STATE not an
  event: open sits at one end, closed at the other. Reversed only after the
  database agrees, so a failed close does not leave a shut padlock over
  still-editable entries.

⚠️ **Correction to this document:** it said 9 assets ship and 7 are unused. That
was wrong — I counted importing *files* rather than referenced *assets*. Four
were unused. Three are now wired and renamed out of `Premium Unlock.json` /
`Sync Data.json` / `prayar_Success.json` (spaces and a typo in asset paths).
`loading.json` is the last one, and S6.2 is its home.

**Tier 1 — five of six done.**

- **3C-4 sign-out autofocus** — `autofocus: true` on Cancel. Signing out is the
  only irreversible action for someone offline, and focus landed on "Sign out
  anyway".
- **3C-6 optimistic prayer check-in** — the tick now moves before the network
  is touched, with a rollback that restores the previous set and rethrows. It
  used to cost two sequential round trips plus a re-read before the checkbox
  responded. The set arithmetic is a plain function (`nextPrayerSet`) with
  tests, because the rollback is only honest if the change is reversible.
- **S5.1 composer audience** — "Goes to 24 members of this circle", inline
  above the field. ⚠️ The **org wall is worded, not counted**: its audience is
  an RLS policy, not a roster, and a number computed in Dart would be a second
  implementation of that policy free to drift from it.
- **S9.2 honours** — see below.
- **S7.3 snackbar screen-reader announce — ALREADY DONE, differently and
  better.** The doc asks for `SemanticsService.announce`. `app_feedback.dart`
  already wraps all three snackbars in `Semantics(liveRegion: true)`, which is
  the idiomatic form; adding the announce made every message speak **twice**,
  so it was reverted. (`announce` is also deprecated in this Flutter version.)

- **S4.1 form pre-filling — mostly already done or N/A.** Checked all six
  instances the section names. Four needed nothing: the programme forms carry
  no circle picker (each screen is already scope-bound), `collected_by` is
  already derived from `currentUserId` in the providers, and there is no "Log
  Prayer form" to pre-select a slot in — prayer is five chips. Two were real
  and are fixed: the **expense month picker offered closed months**, which the
  database is certain to refuse (they are now disabled and labelled "— closed"
  rather than hidden, so the reader knows what to ask the Nazim for); and the
  **add-member pocket dropdown had one option** for a Pocket In-Charge, with a
  "Choose a pocket" validator on a question already answered — now a read-only
  line, kept visible because the form files a person into a specific pocket.

**3D-1 — CollectionTab\<T\>. ⚠️ NOT BUILT, AND SHOULD NOT BE.** The proposed
API takes `List<T>` with a `label` and an `amount`. Measured against the four
tabs, that shape fits exactly one of them:

| Tab | What it actually is |
|---|---|
| `fund_tab` | a period-scoped list of entries — **fits** |
| `aanat_tab` | a roster grouped by circle whose whole purpose is showing people with **no** entry |
| `zaati_aanat_tab` | a year × month **grid**, keyed by member *and* month |
| `special_causes_tab` | a two-level accordion, each cause holding its own entries |

Forcing three of four into a list of labelled amounts costs more than the
duplication did. What they genuinely share is the write guard, so that is what
got shared — see below.

**The real duplication, extracted.** A private `_guarded` existed **five
times** (`aanat_tab`, `fund_tab`, `zakat_screen`, `markaz_screen`,
`finance_expenses_screen`), four of them byte-identical. It owns the
re-entrancy gate that stops a second tap logging a second donation, and the
sentence a closed month produces. Now `MoneyWriteGuard` in
`lib/features/finance/money_write_guard.dart`. `finance_expenses_screen`
deliberately takes only the *message* and keeps its own control flow: its
delete runs from a `Dismissible`, so a silent early-return would leave the list
and the database disagreeing.

**S9.2 — In-Charge honours.** Could not be done as written. The doc says "one
`MoreTile` × 5 files, no router change needed" — but `/member/honours` is
refused by the guard to every role whose root is not `/member`, so the tile
would have been a trapdoor. Honours moved to a shared top-level `/honours`,
the screen wears the member shell only for members and a plain back-button
Scaffold for everyone else, and the tile lives in `SharedMoreTiles` once.

---

## 0. THE HEADLINE: THE DOCUMENT IS STALE

`SUGGESTIONS.md` is two documents concatenated — the Phase-3 structural pass
(lines 1–410) and the owner's own plan (lines 413–1033). Both were written
before the device-test and audit fixing rounds, and **its single biggest
measurement is now inverted:**

| Measured in the doc | Measured now |
|---|---|
| `context.go(` — **188** uses | **52** |
| `context.push(` — **0** uses | **143** |

Section 3B calls that "the highest-value section in the file". It is done. Back
navigation works, and `test/app/navigation_targets_test.dart` holds the line.

**Of 43 items in the file: 20 are done, 19 are still real, 3 are superseded,
and 1 should not be built as written.**

---

## 1. ALREADY DONE — 20 items

Do not re-implement any of these.

| Item | What it asked for | Evidence |
|---|---|---|
| **3B-4, 3B-5** | `push()` for drill-downs | 143 `push` / 52 `go` |
| **3B-3** | Book detail as a sheet | `_BookSheet` in `catalogue_screen.dart` |
| **3C-1** | Hide long-press hint in `readOnly` | `if (!widget.readOnly)` in `aanat_tab.dart` |
| **3C-2** | Password recovery | `resetPasswordForEmail` in `auth_repository.dart` |
| **3C-3** | Profile + Library on six More screens | `shared_more_tiles.dart`, wired into 6 |
| **3C-5** | Retry survives long enough to tap | `duration: onRetry != null ? …` |
| **3C-7** | Debounce the org search | `Debouncer` in `search_screen.dart:45` |
| **3D-4** | One CSV writer | `ListToCsvConverter` in `finance_report.dart:240` |
| **3D-5** | One storage-key parser | `_deleteFromBucket(bucket, url)` |
| **3D-6** | `app_feedback` uses the token scale | 0 × `'Inter'`, 0 × `13.5` |
| **3F-2** | `loadMore` unhandled async error | "⚠️ NO RETHROW" at `audit_provider.dart:107` |
| **S1.1** (half) | PDF font preloading | `_cachedFonts` at `finance_report.dart:249` |
| **S1.2** (most) | Lottie package + assets | `lottie: ^3.1.0`, 9 files in `assets/lottie/` |
| **S3.1** (part) | Fix the trend arrow | `money.dart:32` — three-state `bool? isUp` |
| **S6.1** (part) | Invalidate everything on close | 11 × `ref.invalidate` in `month_close_provider` |
| **S7.1** | `colorTextMuted` contrast | `#8B9CB0` → `#6B7C90` |
| **S8.3** | `app_feedback` design system | same as 3D-6 |
| **S9.1** | Member rank edit path | `set_member_rank` wired, BUG.md item 2 closed |

**3A** (prop drilling) reported "no chain exceeds 2 levels" and that is still
true. Its one suggestion — deleting `RoleShell.profile` — is a DX tidy with no
user-visible effect. Leave it.

---

## 2. SUPERSEDED — 3 items

Real when written; the pain they targeted was removed another way.

- **3B-1 — member detail as a bottom sheet.** The complaint was context loss
  from `go()`. `MemberDetailScreen.open` now pushes a `MaterialPageRoute`, so
  the list and its scroll survive underneath. The sheet is still nicer; it is
  no longer a fix for anything.
- **3B-2 — expense detail inline.** Same reasoning.
- **3D-2's stated payoff.** It justified `MoreScaffold` because "3C-3 becomes
  one change rather than six". `SharedMoreTiles` already achieved that. The
  refactor is still available, but its headline argument is spent.

---

## 3. STILL REAL — 19 items, ranked

### Tier 1 — high value, low risk. Do these first.

**S4.1 — form pre-filling from session state.** The strongest item left in the
file, and untouched. An In-Charge has exactly one circle and is still asked to
pick it; `collected_by` is asked for when `currentUserId` already knows;
the Rudad form has two pickers for a period that is never editable. Every
instance removes a field rather than adding one.

**3C-6 — optimistic prayer check-in.** Still two sequential round trips
(`upsert` → `award_prayer_achievements`) before the checkbox moves, then two
invalidations. This is the app's most repeated interaction — five times a day,
every day, on the cheapest Android. Flip local state first, reconcile after.

**S9.2 — In-Charge honours tile.** One `MoreTile` in `shared_more_tiles.dart`,
route already registered. Staff attend programmes and earn badges and currently
cannot see them. Five minutes.

**S7.3 — snackbars are silent to screen readers.** `SemanticsService.announce`
appears **0 times** in `app_feedback.dart`. Three methods, one line each.

**3C-4 — sign-out dialog autofocus.** No `autofocus` in `session_service.dart`.
One line, lowers the risk of the app's only irreversible action.

**S5.1 — composer shows its audience.** One `ref.watch` + one `Text`. "This will
be posted to 87 members" before you post to 87 members.

### Tier 2 — worth doing, more work

**3E — URL state for finance filters.** `queryParameters` is used **0 times**
in `lib/features/`. The doc said "do this after 3B" — 3B is done, so this is now
unblocked. Makes a month's figures linkable, which is what a finance screen is
for.

**S2.1–S2.5 — Lottie placements.** The foundation is already there and this is
the surprise of the audit: **9 animation files ship in the APK and 7 are never
loaded.** Only `achievement_overlay.dart` and `success_animation.dart` import
lottie. `prayar_Success.json`, `Sync Data.json` and `Premium Unlock.json` are
sitting there matching S2.1, S2.2 and S2.3 exactly. Either wire them up or
delete them — paying the download cost for unused assets is the worst of both.

**S1.1 — splash screen.** The font-preloading half is done. The animation half
is not started. The exit-routing design in the doc (a `splashCompleteProvider`
the router watches, never navigating from inside the splash) is correct and
worth keeping.

**S6.2 — report generation loading state.** Still no feedback during the wait,
though caching the fonts shortened it considerably.

**S3.1 — sparklines on cockpit cards.** The trend-arrow bug is fixed; the
sparkline is not built. The painter pattern now exists twice (`YearStrip`, and
`_BalancePainter` on `/finance/charts`), so this is copy-and-narrow.

**3D-3 — extract Aanat's circle grouping to a provider.** Still recomputed in
`build`.

**S7.4 — semantic labels on state-conveying widgets.** 7 of the named widget
files contain `Semantics`. ⚠️ **That count proves nothing** — I made exactly
this mistake in the first audit, counting usage instead of checking whether the
meaning is in words. Needs a real per-widget read.

### Tier 3 — real, but expensive or lower value

**3D-1 — `CollectionTab<T>`.** The four finance tabs were 2,029 lines when
measured. They are now **2,176** — `aanat_tab.dart` grew from 633 to 780 when
it gained the Fund/Cause toggle. The duplication argument is stronger than when
it was written, and so is the cost of the refactor. The evidence it cites is
still the best argument in the file: one dead-affordance bug needed three
separate fixes across three tabs.

**3D-2 — `MoreScaffold`.** 972 → **1,017** lines. `finance_more_screen.dart` is
375 lines against `library_more_screen.dart`'s 83.

**S8.2 — off-scale font sizes.** 9 remaining `.5` sizes outside the declared
scale.

**S8.1 — de-alias the colour tokens.** ⚠️ **Highest-risk item in the file, and
still entirely undone.** All six alias groups confirmed still sharing a hex:

```
#00B4D8  colorAccent = colorPositive = colorStreak
#0077B6  colorPrimary = colorInflow = colorEmber
#90E0EF  colorAccentLight = colorGold
#E63946  colorRed = colorOutflow
#03045E  colorNavy = colorTextPrimary
```

That last pair is the one that has already bitten: navy text on a navy card,
invisible at 1:1, found on the Islamic date screen. It is also getting worse —
I used `colorGold` for the new Honours podium, adding one more caller to an
alias. Do it in one sitting, one commit, or not at all.

**S3.2 — dashboard cards re-order by urgency.** Effort L, and the payoff is
speculative until the app has real daily use. The one concrete piece —
collapsing the Bazm dashboard's three expense surfaces into one — is already
done (BUG.md item 41).

---

## 4. ONE ITEM I WOULD NOT BUILD AS WRITTEN

**S3.3 — usage-sorted More tiles.** The proposal persists a tap counter per tile
and re-sorts on every load, so "the tiles the user needs float up without
configuration."

They also float up *under the user's thumb*. Muscle memory beats frequency
sorting: once someone knows Rudad is third, a layout that reorders itself
overnight costs them the thing that made it fast. It is a well-known failure
mode — the reason phone keyboards and car controls do not reorder by usage.

The **second half of S3.3 is good and should survive**: splitting each More
screen into a *Daily* section and an *Admin* section, with archive, reassign,
opening balance and role assignment separated behind a labelled header rather
than sitting one thumb-slip away from everyday tiles. That is a fixed,
learnable layout that solves the real problem — dangerous actions sitting next
to routine ones.

---

## 5. WHAT NEEDS SQL

**S5.2 — "Seen" as an RSVP option** is the only remaining item that cannot be
done in Dart. The doc says to "verify the table's answer column has no
constraint blocking new values". It does:

```sql
99u:  CHECK (response IN ('yes', 'no', 'maybe'))
99x:  CHECK (response IN ('yes', 'late', 'maybe', 'no', 'call_me'))
```

So `'seen'` needs a sixth value in a new patch — plus a decision the doc does
not make: `99x` also defines `expected_count` as `response IN ('yes','late')`.
A read receipt must stay out of that view, or "12 seen" starts inflating the
number of people the In-Charge is expecting to feed.

---

## 6. THE HONEST TALLY

Of the file's own **"Top 10 UX improvements by clicks saved"**: 6 are shipped,
2 are superseded, 2 remain (optimistic prayer, and the sheet conversions that
no longer buy much).

Of its **"Top 5 structural changes by impact"**: #1 (`push()` vs `go()`) is
done; #2 (one table, one writer, one refresh signal) is largely done —
`refreshOnChange` now covers rosters, programmes and book requests; #3, #4 and
#5 are untouched and are the three most expensive items in the document.

**That is the shape of what is left:** the cheap high-value work is nearly all
banked, and what remains is either genuinely small (Tier 1, about a day for all
six) or genuinely structural (`CollectionTab`, `MoreScaffold`, de-aliasing).

---

## 7. SUGGESTED ORDER

1. **Tier 1, all six.** About a day, all low-risk, all user-visible.
2. **Decide on the 7 unused Lottie files** — wire or delete. Do not leave them.
3. **S8.1 de-aliasing**, in one sitting, before more callers accumulate.
4. **3E URL state** for the finance filters.
5. Everything else, only once the app has had a clean device pass.

⚠️ **None of this should start before a device round.** Six SQL patches
(109–114) have just gone live and not one of their features has been seen on a
phone. Polishing on top of unverified ground is how item 44 happened — the
Qibla breakage was written down in `LOGS.md` before it shipped, and shipped
anyway.
