# SUGGESTIONS.md — frontend structural improvement plan

Companion to `AUDIT.md` (the forensic pass) and `BUG.md` (the tracker). This
file is **Phase 3 only**: structure, navigation, friction and architecture.
Bugs and dead code live in `BUG.md`.

Every item names a file. Nothing here is generic advice.

## Translating the brief

The brief is written for React. This is Flutter + Riverpod + GoRouter, so each
category maps to its real equivalent. Two are genuinely **N/A** and are marked
so rather than padded:

| Brief | Here |
|---|---|
| Prop drilling | Constructor-parameter chains through widget trees |
| React Context / Zustand | Riverpod providers (already the app's state layer) |
| `useSearchParams` | GoRouter `state.uri.queryParameters` + `context.go` |
| Custom hooks | Extracted provider or a plain function on a model |
| **CSS classes / styled-components** | **N/A** — no CSS. Token audit is `A49`/`A50` in `BUILD.md` |
| **Error boundaries** | `AsyncValue.when` + `ErrorState`, already universal (see 3F) |

---

# 3A — PROP DRILLING ELIMINATION

**Result: no chain in this codebase exceeds 2 levels.**

This is not a gap in the audit — it is a real property of the architecture, and
it is worth stating plainly so nobody "fixes" it. Riverpod is the state layer,
so a widget that needs data reads it with `ref.watch` **at the point of use**
rather than receiving it from a parent. The deepest constructor chains found:

| Chain | Depth | Verdict |
|---|---|---|
| `RoleShell(profile) → AppBottomNav(profile) → _NavItem` | 2 | `profile` is genuinely needed by both; `_NavItem` gets primitives |
| `WallPostCard(post, tally, mine, onRespond) → RsvpBar(tally, mine, onRespond)` | 1 | Deliberate — `rsvp_bar.dart:8-11` documents sharing one bar between the wall card and the member dashboard so the withdraw rule cannot drift |
| `AanatTab → _MuaweinRow(muawein, amount, onTap, onLongPress, onHistory)` | 1 | Leaf row, callbacks injected. Correct |

**One recommendation, and it is small:** `RoleShell` takes `profile` as a
constructor parameter and every dashboard passes it. `role_shell.dart` already
has a `ref`, and `watchProfile(ref)` exists in that very file
(`role_shell.dart:200-201`). Reading it internally would delete the parameter
from seven dashboard call sites. **DX win only, no UX change** — listed for
completeness, not urgency.

---

# 3B — NAVIGATION & DRILL-DOWN REPLACEMENT

This is the highest-value section in the file, because of one measurement:

> **`context.go(` — 188 uses. `context.push(` — 0 uses.**

`go()` **replaces the navigation stack**. `Navigator.canPop()` is therefore
false everywhere, no `AppBar` can render a back button, and **every drill-down
in the app is a one-way trip**. That is BUG.md item 14, and it is the root of
every "click count after" number below.

## 3B-1 — Member detail (the worst offender)

* **File:** `lib/features/shared/member_detail_screen.dart`, reached from
  `circle_members_screen.dart:117`, `bazm_pocket_detail.dart:126`,
  `nazim_members_screen.dart`, `roofka_detail_screen.dart`
* **Current:** tap a roster row → `context.go` → **full-screen replace** → the
  list, its scroll position and any search text are gone
* **Problem:** context loss on the app's most repeated action. An In-Charge
  checking six members re-navigates and re-scrolls six times
* **Suggested:** a **slide-over sheet** (`showModalBottomSheet` with
  `isScrollControlled: true`, `DraggableScrollableSheet` at 0.9). The screen
  body is already extracted as `MemberDetailBody` — it takes no restructuring
* **Clicks: 4 → 1** per member after the first (tap row · read · back · re-scroll
  → tap row · read · swipe down)

```
BEFORE  CircleMembersScreen ──go──▶ MemberDetailScreen   (list destroyed)
AFTER   CircleMembersScreen ──sheet──▶ MemberDetailBody  (list intact beneath)
```

## 3B-2 — Expense detail

* **File:** `lib/features/finance/expense_detail_screen.dart`, reached from
  `expenses_screen.dart` via `'${Routes.finance}/expenses/${e.id}'`
* **Current:** full-page replace, losing the month filter the user set
* **Suggested:** **expandable inline row.** An expense's detail is ~8 fields and
  a split table — it fits under the row. Keep the route for deep links
* **Clicks: 3 → 1** per expense reviewed
* Finance reviews a month in one sitting, so this compounds per row

## 3B-3 — Book detail

* **File:** `lib/features/library/book_detail_screen.dart` ← `books_screen.dart`
* **Current:** full-page replace from a scrolling catalogue
* **Suggested:** **bottom sheet**, same shape as 3B-1. Browsing is inherently a
  return-to-list activity
* **Clicks: 4 → 1** per book

## 3B-4 — Circle / pocket detail (Nazim)

* **Files:** `nazim/circle_detail_screen.dart`, `nazim/pocket_detail_screen.dart`
* **Current:** `/nazim/circles/:id` full replace
* **Suggested:** keep the route — these are genuinely page-sized and deep-link
  worthy — but switch the call to `push()` so the back button works
* **Clicks: 3 → 1** to return

## 3B-5 — The blanket rule

For the remaining ~180 `context.go` calls:

* **`push()`** for anything reached *from* a list or card — every
  `${Routes.x}/${id}` shape
* **`go()`** for tab switches and dashboard roots, where replacing the stack is
  correct

⚠️ Do this **after** 3B-1..4, and re-run `test/app/navigation_targets_test.dart`
(added this session) — it validates every literal target against the router.

---

# 3C — UX FRICTION POINTS

## 3C-1 — Long-press is invisible and, for the Nazim, disabled
* **File:** `lib/features/finance/aanat_tab.dart:157, 185-190`
* **Friction:** undiscoverable affordance + dead affordance
* **Now:** the hint "Long-press a name to log several months at once" renders
  **unconditionally**, including in `readOnly` — where `onLongPress` is null. As
  Nazim you read the hint, long-press, and nothing happens. For Finance the hint
  is at the **bottom of the entire scrolling list**
* **After:** hide the hint when `readOnly`; move it under the section header;
  add a small "⋯ months" affordance on the row itself
* **Clicks: undiscoverable → 1**
* **Implementation:** wrap the hint `Padding` in `if (!widget.readOnly)`, and
  hoist it above the first `_CircleHeader`

## 3C-2 — No password recovery at all
* **File:** `lib/features/auth/login_screen.dart`
* **Friction:** a forgotten password is unrecoverable without a developer
* **Now:** zero occurrences of `resetPasswordForEmail`, `signInWithOtp` or
  "forgot" in the auth layer
* **After:** "Forgot password?" under the password field →
  `supabase.auth.resetPasswordForEmail(email)`
* **Clicks: ∞ → 2**
* **Implementation:** one `TextButton` + one repository method. BUG.md item 35
  also asks for OTP and magic link; the reset link is the smallest useful first
  step

## 3C-3 — Profile and Library unreachable for six of seven roles
* **Files:** `bazm_more_screen.dart`, `circle_more_screen.dart`,
  `finance_more_screen.dart`, `library_more_screen.dart`,
  `nazim_more_screen.dart`, `pocket_more_screen.dart`
* **Friction:** the routes are in `_sharedPrefixes` and reachable, but nothing
  links to them. Only `member_more_screen.dart` offers either
* **Clicks: ∞ → 2** · **Implementation:** two `MoreTile`s × six files
* This is BUG.md items **4 and 9**, which are the same finding

## 3C-4 — Sign-out has no autofocus on the safe action
* **File:** `lib/core/session_service.dart:33-50`
* **Friction:** the destructive action is styled red (correct) but the dialog
  lands focus on the title, so a keyboard or switch user reaches "Sign out
  anyway" first
* **After:** `autofocus: true` on Cancel · **Clicks: unchanged, risk lowered**

## 3C-5 — Errors offering a retry vanish in 4 seconds
* **File:** `lib/core/app_feedback.dart:124-182`
* **Friction:** `showError` takes `retryLabel`/`onRetry` and sets no `duration`,
  so the action disappears before an unfamiliar message can be read
* **After:** `duration: const Duration(seconds: 10)` when an action is present
* **Clicks: lost action → 1**

## 3C-6 — No optimistic update on prayer check-in
* **File:** `lib/providers/prayer_log_provider.dart:89-116`
* **Friction:** each tick is **two** sequential round trips (`upsert`, then
  `award_prayer_achievements`) before the checkbox moves
* **After:** flip local state immediately, reconcile on response, roll back on
  failure · **Wait: ~2 round trips → 0 perceived**
* This is the app's most-repeated interaction — five times a day, every day

## 3C-7 — Search requires no debounce but re-filters per keystroke
* **File:** `lib/providers/search_provider.dart:27-47`
* **Friction:** every keystroke re-runs `SearchQuery.matches` over the full
  roster, allocating a lowercased copy per field per row
  (`search_query.dart:56`)
* **After:** `Debouncer` already exists in `lib/core/debounce.dart` and is
  unused by this path · **Implementation:** debounce `setQuery`, pre-lower the
  haystack at parse time

---

# 3D — COMPONENT ARCHITECTURE

## 3D-1 — The four finance tabs are near-duplicates · **2,029 lines**
* **Files:** `aanat_tab.dart` (633) · `fund_tab.dart` (446) ·
  `special_causes_tab.dart` (510) · `zaati_aanat_tab.dart` (440)
* **Problem:** all four are "a period-scoped collection list with a log sheet, a
  grand total, a CSV export and a `readOnly` mode". The evidence they have
  drifted is in the source: `aanat_tab.dart:149-153` records the same
  dead-affordance bug being fixed **separately** in `fund_tab` and
  `special_causes_tab` — one bug, three fixes
* **Refactor:**

```dart
class CollectionTab<T> extends ConsumerStatefulWidget {
  final String title;
  final bool readOnly;
  final ProviderListenable<AsyncValue<List<T>>> entries;
  final String Function(T) label;
  final double Function(T) amount;
  final Future<void> Function(BuildContext, T)? onLog;
  final Future<void> Function(BuildContext, T)? onLogMany;  // null = no long-press
  final List<List<Object?>> Function(List<T>) csvRows;
}
```

  Keeps each tab's genuine difference (its provider and its log sheet) and
  deletes the four copies of the scaffold, the total row, the export button and
  the `readOnly` gating

## 3D-2 — The seven More screens repeat one structure · **972 lines**
* **Files:** the seven `*_more_screen.dart`
* **Problem:** each is `AppHeader` + `SectionHeader` + a list of `MoreTile` +
  a sign-out tile. `finance_more_screen.dart` is 362 lines against
  `library_more_screen.dart`'s 78, which is the drift
* **Refactor:** `MoreScaffold(sections: List<MoreSection>)` where
  `MoreSection(title, tiles)`. Each screen becomes its data
* **Direct win:** 3C-3 (profile + library links) becomes **one** change to the
  shared list rather than six edits that can be done five-sevenths of the way

## 3D-3 — `aanat_tab.dart` does three jobs
* **File:** `lib/features/finance/aanat_tab.dart` (633 lines)
* **Problem:** renders the grouped list, owns the log-one and log-many sheets,
  **and** does the circle grouping and grand-total arithmetic inline in `build`
  (lines ~120-135)
* **Refactor:** extract the grouping to a provider
  (`aanatByCircleProvider(year, month)`) so `build` stops recomputing it on
  every rebuild and the arithmetic becomes testable

## 3D-4 — Two CSV writers
* **Files:** `lib/core/csv_export.dart` (uses `package:csv`) vs
  `lib/core/finance_report.dart:164-172` (hand-rolled)
* **Problem:** the hand-rolled one stringifies every number, so the statement
  CSV cannot be summed — filed as `A5`
* **Refactor:** delete `_toCsv`/`_cell`, call `ListToCsvConverter` and pass raw
  `num`s

## 3D-5 — Two URL→storage-key parsers
* **File:** `lib/core/storage.dart:132-147` and `:263-279`
* **Refactor:** `Future<void> _deleteFromBucket(String bucket, String? url)`,
  bucket passed rather than baked into a constant (`A24`)

## 3D-6 — Two feedback/type systems
* **File:** `lib/core/app_feedback.dart` hardcodes `fontFamily: 'Inter'` and
  `fontSize: 13.5` five times, plus `radiusSmall + 2` three times
* **Refactor:** use `AppTextStyles.bodyMedium` and a real radius token (`A23`,
  `A50`)

---

# 3E — STATE THAT SHOULD BE URL STATE

GoRouter is already the router, so this is `state.uri.queryParameters` plus a
`context.go` with the query appended. Every item below currently **breaks on
refresh, cannot be shared, and cannot be reached with the back button.**

| # | Component · file | State key | Why it should be URL state | Param |
|---|---|---|---|---|
| 1 | `CollectionScreen` · `finance/collection_screen.dart:39` | `_tabs.index` (4 tabs) | "Look at the Zaati tab" is not sendable; a refresh drops you on Aanat | `?tab=zaati` |
| 2 | `FinanceBreakdownScreen` · `finance/finance_breakdown_screen.dart:41,43,44` | `_tabs.index`, `_year`, `_month` | **Three** pieces of view state; the Nazim cannot be sent a specific month's breakdown | `?tab=&year=&month=` |
| 3 | `AanatTab` · `finance/aanat_tab.dart:38,39` | `_year`, `_month` | Switching tabs resets the period silently | `?year=&month=` |
| 4 | `AuditLog` · `providers/audit_provider.dart:71` | `filter` | Already a **family parameter**, so it is half-way there — it just is not in the URL | `?action=` |
| 5 | `SearchNotifier` · `providers/search_provider.dart:17-23` | query string | An org-wide search result cannot be linked to anyone | `?q=` |

**Read/write pattern:**

```dart
// read, in build
final tab = GoRouterState.of(context).uri.queryParameters['tab'] ?? 'aanat';

// write, replacing rather than stacking history
context.go(Uri(path: Routes.financeCollection,
               queryParameters: {'tab': next}).toString());
```

⚠️ Do this **after** 3B: `go()` with a query is correct for a filter change
(you do not want a back-stack entry per keystroke), so the two changes must be
reasoned about together rather than applied blindly.

---

# 3F — LOADING, EMPTY, AND ERROR STATES

**Result: no gaps. This is the best-covered concern in the codebase.**

| Check | Files |
|---|---|
| `ErrorState` | 62 |
| `ShimmerList` / skeletons | 74 |
| `EmptyState` | 50 |
| `AsyncValue.when(...)` | 61 |
| **Screens using `.when()` with NO `ErrorState`** | **0** |

Every data-fetching surface renders all three states. `ErrorState.fromError`
even keys off the word "timeout" so the message matches the cause
(`timeout_http_client.dart:40-42`).

Two refinements rather than gaps:

1. **`lib/widgets/error_state.dart`** — the retry passes through
   `ref.invalidate`, which is right. Worth confirming each call site invalidates
   the provider the screen *reads* rather than a parent, which is the same class
   of mistake as BUG.md items 1/6.
2. **`lib/providers/audit_provider.dart:88-91`** — `loadMore` sets state then
   `rethrow`s. Fired from a scroll listener without an await, that is an
   unhandled async error with no UI. The only genuine hole in the three-state
   coverage (`A39`).

---
---

# MASTER OUTPUT

## 1. BUGS FIXED — 9

| # | File · line | Bug class | BUG.md |
|---|---|---|---|
| 1 | `lib/widgets/offline_banner.dart:17-18` | Layout — hidden element still on screen | item **7** |
| 2 | `lib/features/member/member_dashboard.dart:529` | Wrong route literal | item **11** |
| 3 | `lib/features/member/member_more_screen.dart:63` | Wrong route literal | item **12** |
| 4 | `lib/providers/pocket_ic_provider.dart:212` | Missing predicate | item **3** |
| 5 | `lib/core/secure_session_storage.dart:63` | Unguarded throw before `runApp` | `A15` |
| 6 | `lib/providers/auth_provider.dart:76` | Error state misread as a valid state | `A29` |
| 7 | `lib/providers/tasks_provider.dart:88` | Inconsistent comparator | `A31` |
| 8 | `lib/core/search_query.dart:63` | Empty needle matches everything | `A3` |
| 9 | `lib/core/money.dart:29` | Two-state record for a three-state fact | `A6` |
| + | `lib/providers/wall_provider.dart:268` | `LIMIT` with no `ORDER BY` | `A30` |

**Guard added:** `test/app/navigation_targets_test.dart` — validates every
literal navigation target against the router. Verified to fail on the exact
`/honours` bug and pass once fixed.

## 2. DEAD CODE DELETED — 5

1. `lib/core/app_exceptions.dart` — **entire file (33 lines)**
2. `lib/core/offline_queue_service.dart` — `static const offline`
3. `lib/core/offline_queue_service.dart` — `clear()`
4. `lib/models/profile.dart` — `isRegularMember` (+ its 8 orphaned assertions in
   `test/models/profile_test.dart`)
5. `pubspec.yaml` — `path_provider`

⚠️ **Correction to my own audit:** I reported `isRegularMember` as having zero
usages. It had **eight, in `test/`** — I had grepped `lib` only. The deletion
still stands (a getter tested but never shipped is dead, and it read a *guest*
as a regular member), but the claim was wrong as stated.

## 3. DEAD CODE ACTIVATED — 0

No candidate survived the evidence test. The nearest was
`lib/core/debounce.dart`, which is **not** dead — it is used by the borrower
search — but is **unused by the org-wide search** that needs it most. That is
filed as an improvement (3C-7), not an activation.

## 4. TOP 10 UX IMPROVEMENTS BY CLICKS SAVED

| # | Change | Before → After |
|---|---|---|
| 1 | Profile + Library tiles on six More screens (3C-3) | ∞ → 2 |
| 2 | Password recovery (3C-2) | ∞ → 2 |
| 3 | Honours / Badges routes ✅ **fixed** | ∞ → 1 |
| 4 | Member detail as a sheet (3B-1) | 4 → 1 |
| 5 | Book detail as a sheet (3B-3) | 4 → 1 |
| 6 | Expense detail inline (3B-2) | 3 → 1 |
| 7 | `push()` for all drill-downs (3B-5) | 3 → 1 per return |
| 8 | Long-press hint discoverable (3C-1) | invisible → 1 |
| 9 | Optimistic prayer check-in (3C-6) | 2 round trips → 0 |
| 10 | Retry survives long enough to tap (3C-5) | lost → 1 |

## 5. TOP 5 STRUCTURAL CHANGES BY IMPACT

1. **`push()` vs `go()` (3B)** — restores back navigation across the whole app;
   one decision, ~180 call sites, unblocks items 14, 32, 33, 42
2. **One table, one writer, one refresh signal** — the root cause behind items
   1, 6, 22 and `A13`. `refreshOnChange` already exists and now covers members
   and programmes; six areas remain
3. **`CollectionTab<T>` (3D-1)** — collapses 2,029 lines of four near-identical
   tabs, and stops one bug needing three fixes
4. **`MoreScaffold` (3D-2)** — collapses 972 lines and makes 3C-3 a single edit
5. **URL state for finance filters (3E)** — makes a month's figures shareable,
   which is what a finance screen is *for*

## 6. PROP DRILLING CHAINS COLLAPSED — 0 required

**No chain exceeds 2 levels.** Riverpod is doing its job: widgets read state at
the point of use. One optional DX tidy (`RoleShell.profile`, 3A). Reported as a
clean result, not an omission.

## 7. DRILL-DOWNS CONVERTED TO INLINE / DRAWER / PANEL

| # | From | To | Clicks |
|---|---|---|---|
| 1 | `member_detail_screen.dart` (full page) | Bottom sheet — `MemberDetailBody` is already extracted | 4 → 1 |
| 2 | `expense_detail_screen.dart` (full page) | Expandable inline row, route kept for deep links | 3 → 1 |
| 3 | `book_detail_screen.dart` (full page) | Bottom sheet | 4 → 1 |
| 4 | `nazim/circle_detail_screen.dart` | Stays a page — `push()` instead of `go()` | 3 → 1 |
| 5 | `nazim/pocket_detail_screen.dart` | Stays a page — `push()` instead of `go()` | 3 → 1 |

---

**Verification at time of writing:** `flutter analyze` clean · **539 offline
tests green** (`--exclude-tags "preview || integration"`) · 2 tests removed with
the dead getter they covered · 1 guard test added.


SUGGESTIONS.md — Muqaddim Frontend Improvement Plan
Phase 3 — Product layer: dashboards, forms, Lottie, design system, finance UX.

COMPANION DOCUMENTS — read these first:
AUDIT.md  — forensic findings with file + line numbers
BUG.md    — bug tracker
SUGGESTIONS_3.md — navigation, prop drilling, friction, URL state, component
architecture. DO NOT duplicate those sections here.

This document covers only what SUGGESTIONS_3.md does not:
Splash screen · Lottie integration · Dashboard intelligence · Form UX ·
Wall UX · Finance UX · Accessibility · Design system cleanup ·
Role-specific gaps not already filed.

Status: Unexecuted.
Execute in order. Section 1 is a prerequisite for everything else.
---
HOW TO READ THIS DOCUMENT
Every item has:
What exists — current state, honest
What it becomes — the improved state
Files touched — exact paths so Claude Code knows where to work
Effort — S (hours) · M (one day) · L (2–3 days)
Cross-references to SUGGESTIONS_3.md are written as `[3B-1]`, `[3C-3]` etc.
Do not re-implement anything that already has a section there.
---
---


owner suggesting 

take this witha grain of salt
also put delibrate lodding screens where they are ned to prelaod the data so it is smooth

SECTION 1 — FOUNDATION
Prerequisites. Ship these before anything else in this document.
---
S1.1 — SPLASH SCREEN + FONT PRELOADING
Effort: M
What exists
No splash screen. The app flashes a white frame before the first screen renders.
The four PDF fonts (`finance_report.dart:186-193`) are re-read and re-parsed on
every single report build — up to 1–2 MB of TTF on the cheapest Android targeted.
The splash window is dead time the user already waits. Use it.
What it becomes
Animation sequence (total: 2000–3000ms):
```
0ms    — colorNavy screen. Silence. (Use the token, not literal black —
         black is harsher than the app's actual dark tone.)
200ms  — Logo rises from below (translateY: +60px → 0) and scales
         (0.7 → 1.0). Curve: easeOutBack — slight overshoot and settle,
         feels alive not mechanical. Duration: 600ms.
800ms  — "Muqaddim" text slides in from the left (translateX: −40px → 0,
         opacity 0 → 1). Curve: easeOutCubic. Duration: 400ms.
1200ms — Text reaches logo's horizontal center.
         Logo jiggles — dampened oscillation, not a random shake:
         translateX: 0 → +6 → −5 → +4 → −3 → +2 → 0px over 300ms.
1500ms — Everything holds. Still. User reads the name.
1800ms — Logo breathes: scale 1.0 → 1.06 → 1.0 over 400ms, easeInOut.
         This is the inhale before the reveal.
2200ms — Login screen rises from the bottom (translateY: full height → 0).
         Logo stays fixed, anchored to its position.
         As login content rises and covers the logo, logo fades out
         (opacity 1.0 → 0.0 over 300ms, starting when login is 60% risen).
         The logo dissolves into the screen it introduced.
2500ms — Splash complete. Auth screen fully visible.
```
Font preloading: During the 2000–3000ms window, fire `Future.wait` on all four
fonts simultaneously. Cache as static finals in `finance_report.dart` so the
first report build reads from memory instead of disk.
```dart
// finance_report.dart — add at top of file
static pw.Font? _poppinsRegular;
static pw.Font? _poppinsSemiBold;
static pw.Font? _notoNaskhRegular;
static pw.Font? _notoNaskhBold;

// In splash, after Future.wait:
FinanceReport._poppinsRegular = loaded[0];
// etc.

// In finance_report.dart build method — check before loading:
_poppinsRegular ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
```
Exit routing: Do NOT navigate from inside the splash. Use
`splashCompleteProvider` (a `StateProvider<bool>`) that the router watches.
While false → redirect every route to `/splash`. When true → normal auth
redirect runs. This keeps all routing decisions in `router.dart`.
Files touched
```
lib/features/splash/splash_screen.dart     — CREATE
lib/app/router.dart                        — /splash route + redirect guard
lib/app/app.dart                           — splashCompleteProvider in listenable
lib/core/finance_report.dart               — static font cache
lib/main.dart                              — confirm init sequence unchanged
```
Hard constraints
No new packages. Pure Flutter `AnimationController` + `AnimatedBuilder`.
No native splash (do not touch android/ or ios/). That is a separate task.
All colours and typography from `theme.dart` tokens only. No hardcoded values.
`AnimationController` disposed in `dispose()`.
---
S1.2 — LOTTIE INTEGRATION FOUNDATION
Effort: S
What exists
`lottie` is not in `pubspec.yaml`. No asset folder structure exists for animations.
What it becomes
Add `lottie: ^3.x` to `pubspec.yaml`. Create the asset directory:
```
assets/
  lotties/
    prayer_success.json    ← new, sourced from LottieFiles
    sync_data.json         ← new, sourced from LottieFiles
    lock_unlock.json       ← new, single file played forward/reverse
    achievement.json       ← already owned
    badge_unlock.json      ← already owned
    champion.json          ← already owned
```
Create `lib/widgets/lottie_player.dart` — a thin wrapper used by every
placement in Section 2:
```dart
class LottiePlayer extends StatelessWidget {
  final String path;          // asset path
  final double size;
  final bool repeat;
  final AnimationController? controller;  // null = fire and forget

  // Named constructors for the three patterns used in this app:
  const LottiePlayer.once({required this.path, required this.size});
  const LottiePlayer.loop({required this.path, required this.size});
  const LottiePlayer.controlled({
    required this.path,
    required this.size,
    required AnimationController this.controller,
  });
}
```
The wrapper handles: graceful null if the JSON is missing, `LottieDelegates`
color mapping to app tokens, correct `repeat` behaviour per constructor.
Asset sourcing rules
MIT licensed only. Source from lottiefiles.com.
Under 50 KB per file.
No hardcoded colours in the JSON — use `LottieDelegates` to map to
`colorAccent`, `colorNavy`, `colorSuccess` from `theme.dart`.
---
---
SECTION 2 — LOTTIE PLACEMENTS
Prerequisite: S1.2 must be complete.
Each placement is independent — execute in any order within this section.
---
S2.1 — PRAYER SUCCESS
Effort: S
File: `lib/features/prayer/prayer_log_screen.dart`
Lottie: `assets/lotties/prayer_success.json`
Trigger: write succeeds (not on tap — on confirmed server response).
Sequence: tap → optimistic tick (from [3C-6] optimistic update) → write →
success → animation plays once at 48×48px overlaid on the checkbox.
On failure: no animation, untick, show error snackbar.
Do not loop.
---
S2.2 — SYNC DATA
Effort: S
Files: `lib/widgets/offline_banner.dart`, `lib/core/connectivity_service.dart`
Lottie: `assets/lotties/sync_data.json`
Two states of the same animation:
Syncing in progress (`syncPending()` running): loop at 60% opacity — "working"
Sync complete: play once at 100% opacity, then banner exits
The banner exit animation (the `ClipRect` fix from BUG.md item 7) is a
prerequisite for this. The Lottie replaces the static "syncing…" text only.
---
S2.3 — LOCK / UNLOCK (MONTH CLOSE)
Effort: S
File: `lib/features/finance/month_close_screen.dart`
Lottie: `assets/lotties/lock_unlock.json`
One JSON file, four controller states:
```dart
// Month is OPEN (static, unlocked):
_controller.animateTo(1.0, duration: Duration.zero)

// Closing the month (animates to locked):
_controller.reverse()   // open → closed

// Month is CLOSED (static, locked):
_controller.animateTo(0.0, duration: Duration.zero)

// Reopening (Nazim only, animates to unlocked):
_controller.forward()   // closed → open
```
Source a lock_unlock.json whose natural forward direction is
closed → open, so reverse() feels like locking. This replaces the
static lock icon on the month close screen entirely.
Pairs with S6.1 (the 3-step close flow) — implement both together.
---
S2.4 — ACHIEVEMENT OVERLAY
Effort: S
File: `lib/widgets/achievement_overlay.dart`
Lottie: `assets/lotties/achievement.json` (already owned)
`AchievementQueueNotifier` already dequeues celebrations. The overlay widget
already exists. If `achievement.json` is not already playing here, add it:
Plays once on overlay mount
Achievement name and description appear below the animation
`Semantics(liveRegion: true)` on the wrapper — confirmed missing in audit
Auto-dismiss after animation completes + 800ms hold
---
S2.5 — STREAK MILESTONE
Effort: S
File: `lib/widgets/streak_badge.dart`
Lottie: `assets/lotties/champion.json` (milestones) · `badge_unlock.json` (increments)
Trigger: streak value changes — use `didUpdateWidget` to detect delta.
Do not play on every build.
```dart
@override
void didUpdateWidget(StreakBadge old) {
  super.didUpdateWidget(old);
  if (widget.streak != old.streak) {
    final isMilestone = [7, 30, 100, 365].contains(widget.streak);
    isMilestone ? _playChampion() : _playBadgeUnlock();
  }
}
```
---
---
SECTION 3 — DASHBOARD INTELLIGENCE
The dashboard is currently a report. It becomes a cockpit.
Data for all of this already exists in providers — this is display logic only.
---
S3.1 — FINANCIAL COCKPIT CARDS GET TREND SIGNALS
Effort: M
Files: `lib/features/nazim/nazim_dashboard.dart`,
`lib/features/finance/finance_dashboard.dart`
What exists
Cockpit cards show a number. No direction, no context. `donationVelocityProvider`,
`yearFlowProvider` and `financeHealthProvider` exist and are fetched — none of
their trend data surfaces on the dashboard.
What it becomes
Every financial cockpit card gains:
1. Delta label — inline, below the number:
```
+12% vs last month   (colorSuccess)
 −8% vs last month   (colorRed)
  —  no change       (colorTextMuted — NOT colorPositive, see S8.1)
```
2. 6-bar sparkline — drawn with `CustomPaint`, no chart library:
Current month + 5 prior months from `yearFlowProvider`
Bars sized relative to the max in the window
Height: 24px, width fills card, rendered below the delta label
30 lines of canvas code maximum — this is not a chart screen
Fix the trend arrow bug simultaneously (`money.dart:29`, BUG.md A6):
Replace the two-state `isUp: bool` with a three-state enum:
```dart
enum TrendDirection { up, down, flat }
// (label: String, direction: TrendDirection)
// Callers switch on direction, not on isUp.
// flat renders as colorTextMuted em dash, not a green arrow.
```
Files touched
```
lib/core/money.dart                          — TrendDirection enum, fix A6
lib/features/nazim/nazim_dashboard.dart      — sparkline + delta on cockpit cards
lib/features/finance/finance_dashboard.dart  — same
lib/widgets/sparkline_painter.dart           — CREATE (CustomPainter, ~30 lines)
```
---
S3.2 — DASHBOARD CARDS SURFACE TIME-SENSITIVE ITEMS FIRST
Effort: L
Files: All `*_dashboard.dart` files
What exists
Cockpit cards in a static order. Same every time, same for every user of the role.
What it becomes
Cards re-order based on what is most urgent right now. No new data fetching —
all signals already exist in providers.
Nazim dashboard — priority rules:
Month closes in ≤ 5 days → close-month card moves to position 1,
shows "Closes in N days" in `colorWarning`
Rudad unsubmitted for current month → Rudad reminder card at position 1
Finance health score below threshold → health card at position 1
Circle In-Charge dashboard:
Last programme attendance not marked → attendance card at top,
shows programme name and date
Any member missed 3+ consecutive programmes → "Follow up" card
showing member count (count only — not names, per the privacy decision
in `prayer_log_provider.dart:140-157`)
Bazm In-Charge dashboard:
Collapse the three expense-review surfaces to one card (audit item 41):
`lib/features/bazm/bazm_dashboard.dart:86-120` has three surfaces
(cockpit card count + cockpit card total + section list) all going to
`/bazm/expenses`. One card: "Pending Expenses · N · PKR X". One tap.
Finance dashboard:
Day ≥ 25 of month → close-month card appears with pre-check pass/fail
inline. User sees status without navigating to the close screen.
Implementation pattern
Each dashboard builds a `List<CockpitCardData>` and sorts it by a
`priority` int before rendering. Priority is derived from provider state
already loaded. No new network calls.
---
S3.3 — MORE SCREEN BECOMES ADAPTIVE
Effort: M
Files: All `*_more_screen.dart` (7 files)
Note
The `MoreScaffold` refactor is in SUGGESTIONS_3.md [3D-2]. Implement that
first. This section adds behaviour on top of the shared scaffold.
What it becomes
1. Usage-sorted tiles
Persist a tap counter per tile in `SharedPreferences`:
key: `'more_tap_${role}_${tileId}'`, incremented on every tap.
On load, sort within each section by tap count descending.
After a week of real use, the tiles the user needs float up without configuration.
2. Two sections per screen
Daily — workflow tiles sorted by frequency
Admin — destructive or rare tiles (archive, reassign, opening balance,
role assignment). Separated by a labelled `SectionHeader`, not buried in the list.
Admin tiles per role:
Nazim: archive circle, archive pocket, role assignment, opening balance
Circle IC: archive circle (own), reassign member
Bazm IC: reassign member to pocket
Finance: opening balance, month close (shortcut)
All: sign out (always last, always Admin)
---
---
SECTION 4 — FORM UX
Forms pre-fill from session state. If a field has one valid value for this
user, remove it. If it has a highly probable value, pre-select it.
---
S4.1 — FORM PRE-FILLING ACROSS THE APP
Effort: M
Files: Every form screen in `lib/features/`
Rule
Derive from session state. Do not ask the user for something the app already knows.
Specific instances
Add Programme form
`circle_id` — an In-Charge has exactly one circle.
Pre-select it. Hide the picker for In-Charges. Show it only for Nazim
(who can add to any circle). The picker is one `if (isNazim)` wrap.
Log Donation form
`collected_by` — derive from `currentUserId`. Remove from the form entirely.
This also fixes the API design smell (author as parameter) flagged in
`announcements_provider.dart:38` and `tasks_provider.dart:41`.
Log Prayer form
Pre-select the current prayer slot using `currentPrayer` from
`prayer_schedule.dart`. The user is tapping at a specific time — the app
knows which prayer that is. Let them override, but start there.
Log Expense form
`month` and `year` — default to current open month. If closed, default to
next and show a notice: "Current month is closed. Logging to January."
`circle_id` — same rule as programmes.
Rudad form
`month` and `year` — always the current period. These are never editable.
Replace the pickers with a label: "December 2024". Remove 2 fields.
Add Member form
`circle_id` and `pocket_id` — for Bazm IC, pre-select their own circle
and pocket. For Nazim, show both pickers.
---
---
SECTION 5 — WALL UX
The wall is the app's primary communication surface. It should feel like one.
---
S5.1 — COMPOSER SHOWS AUDIENCE BEFORE POSTING
Effort: S
File: `lib/features/wall/wall_compose_screen.dart` (or wherever composition lives)
Below the scope selector, show inline text — not a dialog, not a blocker:
```
"This will be posted to 87 members of Al-Noor Circle"
"This will be visible to all 142 members of the organisation"
```
The count comes from `circleRosterCount` or `orgMemberCount`, already loaded.
This is one `ref.watch` + one `Text` widget. It appears as the scope changes,
not as a confirmation step.
---
S5.2 — ADD "SEEN" AS AN RSVP OPTION
Effort: S
Files: `lib/providers/wall_provider.dart`, `lib/widgets/rsvp_bar.dart`
A lightweight acknowledgement that requires no commitment:
Label: "Seen" (or "اطلاع" for Urdu)
Answer value: `'seen'` stored in `wall_post_responses`
Shows as a count on the tally: "12 seen"
Does not appear in the RSVP summary for events (attending/not attending counts)
— it is a read receipt, not a vote
`rsvp_bar.dart` already supports multiple answer types. Adding `'seen'` is
one new chip + one new count in `_summary`.
The `wall_rsvp_counts` table and `rsvp_bar.dart:41-52` already handle the
rendering logic. Verify the table's answer column has no constraint blocking
new values before adding.
---
---
SECTION 6 — FINANCE UX
Finance handles real money. The UX should match that weight.
---
S6.1 — MONTH CLOSE IS A 3-STEP FLOW, NOT A BUTTON
Effort: M
File: `lib/features/finance/month_close_screen.dart`
What exists
Pre-close checks + a close button + a result. The audit confirms (BUG.md item 22)
that after closing, surrounding figures stay stale and only a lock icon appears.
The lock animation (S2.3) pairs with this — implement both together.
What it becomes
A `DraggableScrollableSheet` with three forward-only steps:
Step 1 — Summary
"You are closing December 2024"
	
Total inflow	PKR 82,000
Total outflow	PKR 61,000
Closing balance	PKR 21,000
Zakat held	PKR 5,000 ← shown separately, not in the totals
All figures from providers already loaded on this screen.
The Zakat line is the visual implementation of the "cage" fix (BUG.md items 19/20/21) —
it makes the separation visible to the Nazim, not just mathematically correct.
Step 2 — Checklist
Pre-close checks with inline pass/fail. Each failed check is tappable:
✅ All pocket expenses reviewed
✅ Zakat submitted or accounted for
❌ Rudad not submitted → tap → navigates to Rudad screen
The close button is disabled until all checks pass.
Step 3 — Confirm
"Hold to close December 2024"
Hold-to-confirm button: press and hold 2 seconds, a progress ring fills.
Prevents accidental taps on an irreversible action.
On confirm: play `lock_unlock.json` in reverse (locking animation from S2.3).
On success: invalidate the full provider list (BUG.md item 22 fix):
```dart
ref.invalidate(monthlySummaryProvider);
ref.invalidate(yearFlowProvider);
ref.invalidate(yearToDateProvider);
ref.invalidate(monthlyReportDataProvider);
ref.invalidate(closedMonthsProvider);
ref.invalidate(isMonthClosedProvider);
ref.invalidate(preCloseChecksProvider);
ref.invalidate(carryForwardProvider);
ref.invalidate(financeHealthProvider);
```
---
S6.2 — FINANCE REPORT GENERATION HAS A LOADING STATE
Effort: S
File: `lib/features/finance/monthly_report_screen.dart`
What exists
User taps "Generate Report". 2–4 second wait on cheap Android (font loading,
PDF layout, share sheet). Zero feedback during the wait.
After S1.1 ships, fonts are preloaded and this drops to ~400ms. The loader
is still correct at any duration.
What it becomes
```
Tap "Generate Report"
  → Button text: "Generating…", disabled
  → sync_data.json Lottie plays inline below the button (loop, "working")
  → share sheet opens
  → Lottie stops, button re-enables

On error:
  → Lottie stops
  → Error snackbar with retry (duration: 10s per S7.3 below — not 4s)
```
---
---
SECTION 7 — ACCESSIBILITY
Two measured contrast failures. Fix before shipping to new users.
---
S7.1 — colorTextMuted FAILS WCAG AA
Effort: S
File: `lib/app/theme.dart:29`
`colorTextMuted` `#8B9CB0` on `colorSurface` `#F7FAFD` = 2.69:1.
WCAG AA: 4.5:1 for body text, 3:1 for large text. Fails both.
Change to `#5F7282` — clears 4.5:1 against the same surface.
Verify with a contrast checker before committing. Used in 4 files — check each
after the change for visual regressions.
Do not confuse with `colorTextSecondary` `#5A6E85` which measures 5.01:1 and passes.
---
S7.2 — colorWarning USED AS TEXT
Effort: S
File: `lib/app/theme.dart:24` + 14 usage files
`colorWarning` `#F59E0B` = 2.15:1 against white. Fails both text and
non-text UI thresholds.
Do not change the token value. Audit all 14 usages:
As icon color only → acceptable if a text label accompanies it
As text color → change text to `colorTextPrimary`, keep the warning icon
As border or background → acceptable if not the sole meaning signal
---
S7.3 — SNACKBARS ARE SILENT TO SCREEN READERS
Effort: S
File: `lib/core/app_feedback.dart`
Flutter does not announce `SnackBar` content automatically. Every success,
info and error in the app is invisible to a screen reader.
In each of the three `show*` methods, add:
```dart
SemanticsService.announce(message, TextDirection.ltr);
```
Three methods, one line each. Also: errors with a retry action should use
`duration: const Duration(seconds: 10)` — the current 4-second default lets
the action disappear before an unfamiliar message can be read (BUG.md A7).
---
S7.4 — SEMANTIC LABELS ON STATE-CONVEYING WIDGETS
Effort: S
Files: `lib/widgets/status_badge.dart` · `streak_badge.dart` ·
`milestone_badge.dart` · `budget_bar.dart` · `progress_card.dart` ·
`stat_counter.dart` · `cockpit_card.dart`
Each conveys meaning through colour or shape alone. A screen reader gets the
number, not what it means. Wrap each in `Semantics`:
```dart
// streak_badge.dart
Semantics(label: '$streak day prayer streak', child: ...)

// budget_bar.dart
Semantics(label: 'Budget: PKR $used of PKR $total used. ${pct}% spent.', child: ...)

// cockpit_card.dart
Semantics(label: '$title: $value', child: ...)

// status_badge.dart — already has text, add excludeSemantics: true on the
// icon and keep the text's own semantics
```
---
---
SECTION 8 — DESIGN SYSTEM CLEANUP
The theme exists. Make everything use it.
---
S8.1 — DE-ALIAS THE COLOUR TOKENS
Effort: S
File: `lib/app/theme.dart`
Six colour values carry multiple names. Changing "the accent" silently changes
"positive", "streak" and "inflow". These are aliases, not a semantic layer —
which is worse than having no names:
Value	Current aliases	Action
`#00B4D8`	`colorAccent`, `colorPositive`, `colorStreak`	Keep `colorAccent`. Give `colorPositive` and `colorStreak` their own `const` values (same hex for now, independently changeable later)
`#0077B6`	`colorPrimary`, `colorInflow`, `colorEmber`	Keep `colorPrimary`. Separate `colorInflow` and `colorEmber`
`#90E0EF`	`colorAccentLight`, `colorGold`, `colorDarkTextSec`	Three different meanings. Separate all three
`#E63946`	`colorRed`, `colorOutflow`	Separate — an error red and an accounting outflow are not the same concept
`#0E4EB2`	`colorViolet`, `colorDarkCardElev`	Separate
`#03045E`	`colorNavy`, `colorTextPrimary`	Separate — a background and a text colour being the same token means every dark-mode consideration changes both
After separating: global find/replace across `lib/` so each usage refers to
the semantically correct token. `colorStreak` in `streak_badge.dart`,
`colorInflow` in finance cards, `colorOutflow` in expense rows.
Note: `colorSuccess` `#10B981` is the only real green. `colorPositive` currently
points at cyan, not green. After the split, `colorPositive` can be corrected
to `colorSuccess` or kept as a separate concept — but the aliasing makes this
impossible to reason about today.
---
S8.2 — REMOVE OFF-SCALE FONT SIZES
Effort: S
Files: `lib/app/theme.dart:339,869,989` · `lib/core/app_feedback.dart:52,111,149` ·
`lib/widgets/app_card.dart:206,217` · `lib/widgets/daily_hadith_card.dart:325` ·
`lib/widgets/prayer_times_widget.dart:189` · `lib/widgets/primary_button.dart:157`
Declared scale: 11 · 13 · 14 · 15 · 16 · 18 · 20 · 22 · 24 · 28 · 32
Off-scale values in use: 11.5 · 12.5 · 13.5 · 14.5
For each: round to the nearest scale step. If something "looks too big" after
rounding, adjust `letterSpacing` or `fontWeight` — not the size.
The three violations inside `theme.dart` itself are why the practice got
established. Fix those first.
---
S8.3 — app_feedback.dart JOINS THE DESIGN SYSTEM
Effort: S
File: `lib/core/app_feedback.dart`
`fontFamily: 'Inter'` and `fontSize: 13.5` hardcoded five times.
`BorderRadius.circular(radiusSmall + 2)` — radius 12 — used three times.
12 exists nowhere in the token scale (`radiusSmall` = 10, `radiusCard` = 18).
Replace all five `TextStyle(fontFamily: 'Inter', fontSize: 13.5 ...)` with
the appropriate `AppTextStyles` equivalent.
Replace `radiusSmall + 2` with `radiusSmall` or `radiusCard` — whichever is
visually closer. Do not introduce a new value.
---
---
SECTION 9 — ROLE-SPECIFIC GAPS
Features missing for specific roles. Not bugs — absent.
---
S9.1 — MEMBER RANK HAS NO EDIT PATH
Effort: M
Files: `lib/features/bazm/add_pocket_member_screen.dart:262`,
member detail screens
`rank` is written once at member creation and never again. The Rudad counts
members by `org_members.rank` (`rufaqa` / `karkunan` / `shaheen` / `member`),
so a member whose rank changes in reality cannot have it reflected in the app.
Add a rank selector to the member detail screen, visible to Bazm In-Charge only.
Writes `org_members.rank` only — not `profiles.role`. These are different axes
and the UI label must make that clear: "Halqa Rank" not "Role".
The selector should show the four values with Urdu labels alongside the
transliterated ones so the distinction is unambiguous.
---
S9.2 — IN-CHARGES HAVE NO PATH TO THEIR OWN HONOURS
Effort: S
Note: Profile and Library tiles for all More screens are already filed in
SUGGESTIONS_3.md [3C-3]. This item covers Honours specifically, which
[3C-3] does not address.
`_memberTabs` in `app_bottom_nav.dart` has an Honours tab. No In-Charge tab
set does. Staff attend programmes and earn badges — the audit confirms this
gap at `role_shell.dart:52-53`.
Add a "My Honours" tile to every In-Charge More screen.
Route: `'${Routes.member}/honours'` — already registered, already accessible.
One `MoreTile` × 5 files. No router change needed.
---
---
EXECUTION ORDER
``` — Foundation (prerequisite for everything below)
  S1.1  Splash screen + font preloading
  S1.2  Lottie package + asset folder + LottiePlayer wrapper

 — Lottie placements
  S2.1  Prayer success
  S2.2  Sync data
  S2.3  Lock/unlock — implement alongside S6.1
  S2.4  Achievement overlay
  S2.5  Streak milestone

 — Dashboard + forms + wall
  S3.1  Financial cockpit trend signals + sparklines + money.dart A6 fix
  S3.2  Role-aware dashboard card ordering
  S3.3  More screen adaptive sorting (after SUGGESTIONS_3.md 3D-2 MoreScaffold)
  S4.1  Form pre-filling from session state
  S5.1  Wall composer audience preview
  S5.2  Wall "Seen" RSVP option
  S9.2  In-Charge honours path

 — Finance UX + accessibility + design system + role gaps
  S6.1  Month close 3-step flow (implement with S2.3)
  S6.2  Report generation loading state
  S7.1  colorTextMuted contrast fix
  S7.2  colorWarning usage audit
  S7.3  Snackbar screen reader + error duration fix
  S7.4  Semantic labels on state widgets
  S8.1  De-alias colour tokens (do in one sitting, one commit)
  S8.2  Off-scale font sizes
  S8.3  app_feedback.dart design system alignment
  S9.1  Member rank edit
```
---
