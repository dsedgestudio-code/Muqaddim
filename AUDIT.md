# AUDIT.md — forensic pass over the Muqaddim codebase

Started 2026-08-29. Every file read in full before being documented. Findings
that are actionable are mirrored into `BUG.md` as numbered items so they can be
fixed in bulk.

## Scope and honest accounting

| | |
|---|---|
| Hand-written Dart | **221 files, ~50,200 lines** |
| Generated Dart (`*.g.dart`) | 40 files — **skipped, with reason** (see below) |
| SQL patches | 46 files, 12,511 lines |
| Tests | 52 files, 7,558 lines |

**Generated files are skipped deliberately, not silently.** `*.g.dart` is
emitted by `build_runner` from the annotations in its partner file. A finding in
one is a finding about the annotation, not about the file, and editing it is
overwritten on the next build. They are audited *through* their source.

### Adapting the brief

The audit template is written for React on the web — `useEffect` dependency
arrays, `React.memo`, `localStorage`, `dangerouslySetInnerHTML`, Tailwind
spacing. This codebase is Flutter/Dart against Supabase. Each category is mapped
to its real equivalent rather than skipped or invented:

| Brief | This codebase |
|---|---|
| `useEffect` deps, stale closures | Riverpod `ref.watch`/`ref.read`, `initState`, `didChangeDependencies` |
| `React.memo` / `useCallback` | `const` constructors, `ref.watch(p.select(...))`, widget splitting |
| List virtualization | `ListView.builder` vs `Column`/`ListView(children:)` |
| `localStorage` | Hive boxes, `SharedPreferences`, `FlutterSecureStorage` |
| Event listener leaks | `StreamSubscription`, `AnimationController`, `TextEditingController`, `Timer` not disposed |
| XSS / `dangerouslySetInnerHTML` | RLS gaps, PostgREST filter injection, secrets in the bundle |
| `==` vs `===` | Unchecked `as` casts, `!` force-unwraps, `num`→`int` coercion |
| CSRF | N/A — bearer tokens, not cookies. **Marked N/A, not invented.** |

---

# PASS 1 — `lib/core/` (25 hand-written files, 2,749 lines)

Infrastructure: the Supabase client, session storage, the offline queue, file
storage, money formatting, prayer and calendar maths, and four repositories.
Highest blast radius in the codebase — every screen sits on this.

═══════════════════════════════════════
FILE: lib/core/supabase_config.dart
LINES: 16
PURPOSE: Holds the Supabase project URL and the public anon key as constants.
═══════════════════════════════════════

BUGS — none.

PERFORMANCE — N/A.

OPTIMIZATION
- [11–16] No environment switch. URL and key are compile-time constants, so
  there is no way to point a build at a staging project without editing source.
  Not a bug today (one project exists) but it is why any future staging work
  starts with a refactor.

SECURITY
- [12–16] **NOT a finding.** The anon key is public by design, is embedded in
  every client build, and all access control is RLS. The file says so at lines
  7–9 and is correct. Recorded here explicitly so a future audit does not
  re-raise it.

═══════════════════════════════════════
FILE: lib/core/supabase_service.dart
LINES: 48
PURPOSE: Exposes the Supabase client as a global getter and as a Riverpod
provider, plus `currentUserId` and a shared `23505` duplicate-error test.
═══════════════════════════════════════

BUGS
- [48] **LOW** — `isDuplicateError` matches `e.toString().contains('23505')`.
  Any error whose message merely *contains* that digit string is treated as a
  unique violation. A server message quoting an amount of 23505, or a uuid
  containing it, would be silently mis-handled as "already exists". Silent.
  A `PostgrestException.code == '23505'` check is exact and available.

OPTIMIZATION
- [21] vs [29] — two ways to reach the same client. The doc comment calls the
  global "backward compatibility during the incremental migration". See the
  cross-cutting finding: **the migration stalled at 5 files out of 36.**

═══════════════════════════════════════
FILE: lib/core/secure_session_storage.dart
LINES: 96
PURPOSE: Stores the Supabase session in the platform keystore instead of
plaintext SharedPreferences, migrating any existing plaintext token once.
═══════════════════════════════════════

BUGS
- [63] **HIGH** — `await _storage.read(key: _key)` sits OUTSIDE the `try` that
  begins at line 66. `FlutterSecureStorage.read` throws
  `PlatformException` on a device whose Keystore is corrupt or has been
  invalidated (this happens after some OS upgrades and after a biometric reset).
  That exception propagates out of `initialize()`, out of
  `Supabase.initialize()` in `main()`, and **the app cannot start at all** —
  no error screen, because it fails before `runApp`. Loud, but fatal and
  unrecoverable without clearing app data.
  Trigger: corrupt keystore entry. Fix: move line 63 inside the `try`.
- [84, 87–88, 92, 95] **MEDIUM** — none of the four `LocalStorage` overrides has
  a `try/catch`. A transient keystore failure on `accessToken()` throws into
  Supabase's auth refresh path rather than being treated as "no session", so
  the user gets an unhandled exception instead of a sign-in screen.

SECURITY
- [25–95] **Correct and worth preserving.** Access and refresh tokens in
  EncryptedSharedPreferences/Keychain rather than plaintext XML, migration is
  write-then-delete, `first_unlock_this_device` keeps the token out of iCloud
  backups. This is the single best-implemented file in `lib/core`.

═══════════════════════════════════════
FILE: lib/core/session_service.dart
LINES: 60
PURPOSE: Confirms sign-out when offline or with queued writes, then signs out.
═══════════════════════════════════════

BUGS
- [58] **CRITICAL** — `supabase.auth.signOut()` does not clear the offline
  queue, and the code comment at lines 16–18 states this is deliberate: *"the
  next person to sign in inherits it"*. That is a data-integrity and
  attribution failure, not a warning-copy problem. See the full write-up under
  `offline_queue_service.dart` [84]. The dialog tells the user their changes
  "sync the next time someone signs in here" — which is exactly the bug,
  described as a feature.

UX / CLICK REDUCTION
- [33–50] Sign-out confirmation: 2 clicks (More → Sign out → confirm = 3).
  Minimum viable: 2 when online with an empty queue, which the code already
  short-circuits at line 22. Correct as written.
- [45] "Sign out anyway" in `colorRed` is the confirming action; `Cancel` is
  the safe one and is styled identically to a normal button. Destructive-action
  colour is right, but there is no `autofocus` on Cancel.

ACCESSIBILITY
- [35–49] **WCAG 2.4.3 (A)** — `AlertDialog` traps focus correctly (Flutter
  handles this), but no `autofocus` is set, so the screen-reader landing point
  is the title rather than the safer action.

═══════════════════════════════════════
FILE: lib/core/app_exceptions.dart
LINES: 33
PURPOSE: Four typed exception classes for auth, closed months, role checks and
offline states.
═══════════════════════════════════════

BUGS
- [2–6] **LOW** — `NotAuthenticatedException extends StateError` and overrides
  `message` with a getter. `StateError.toString()` reads the superclass field,
  so `print(e)` renders `Bad state: Not authenticated`, never the friendly
  message the class was written to provide. Silent: the nicer string is simply
  never seen.

OPTIMIZATION
- [1–33] **DEAD FILE.** Verified by grep across all of `lib`:
  `NotAuthenticatedException` — **0 uses**. `ClosedMonthException` — **0 uses**.
  `UnauthorizedRoleException` — **0 uses**. `OfflineException` — 1 use, which is
  `OfflineQueueService.offline` (line 132 of that file), which itself has **0
  uses**. The entire file and the const that references it are unreachable.
  → `BUG.md` **D1**.

═══════════════════════════════════════
FILE: lib/core/connectivity_service.dart
LINES: 20
PURPOSE: Listens for connectivity changes and drains the offline queue on
reconnect.
═══════════════════════════════════════

BUGS
- [12] **HIGH** — `isOnline = result != ConnectivityResult.none`. `connectivity_plus`
  reports whether a **network interface is attached**, never whether the
  internet is reachable. A phone joined to a captive-portal wifi, a hotel
  network, or a mobile connection with no data balance all report
  `ConnectivityResult.wifi`/`.mobile`. The queue then drains into failures.
  **This is the prime suspect for BUG.md item 7** (offline banner shows while
  online) — confirm against `lib/widgets/offline_banner.dart` in Pass 5.
- [10] **MEDIUM** — the `StreamSubscription` is never stored and never
  cancelled. A second `init()` call double-subscribes and every reconnect then
  runs `syncPending()` twice concurrently. Nothing prevents a second call.
- [10] **MEDIUM** — `onConnectivityChanged` in `connectivity_plus` 5.x emits a
  single `ConnectivityResult`; 6.x+ emits `List<ConnectivityResult>`. The pin
  is 5.0.2 and 7.3.1 is available. Any future bump silently changes this type
  and this file is where it breaks.
- [11] **LOW** — `_lastResult == null` counts as "was offline", so the first
  event after launch always triggers a drain. Harmless, arguably intended, but
  undocumented.

OPTIMIZATION
- [15] No re-entrancy guard around `syncPending()`. Connectivity flapping (a
  train, a lift) fires overlapping drains — see `offline_queue_service` [84].

═══════════════════════════════════════
FILE: lib/core/offline_queue_service.dart
LINES: 133
PURPOSE: Queues writes that fail for transport reasons into a Hive box and
replays them when the network returns.
═══════════════════════════════════════

BUGS
- [84 + session_service.dart:58] **CRITICAL — queued writes replay under the
  WRONG USER.** The queue is device-scoped and survives sign-out. Sequence:
  user A works offline (attendance rows carrying `marked_by: A`), signs out,
  hands the phone to user B, B signs in, the network returns,
  `ConnectivityService` fires `syncPending()`. The rows are now POSTed with
  **B's bearer token**. Two outcomes, both bad:
  (a) RLS refuses → `PostgrestException` → **line 110–113 deletes the row** →
      A's work is destroyed silently, and A is told it was saved;
  (b) RLS permits → rows land attributed to A but authored by B, and any
      `auth.uid()`-derived column on the server disagrees with the payload.
  Trigger: any shared device, which the app explicitly supports (dormant
  accounts, one phone per pocket). Silent in both branches.
  → `BUG.md` **A1**.
- [110–113] **CRITICAL** — every `PostgrestException` deletes the queued row.
  The comment reasons that the server "will say no again", which is true for a
  constraint violation and **false for an expired JWT**: PostgREST answers 401
  with `PGRST301`, which surfaces as a `PostgrestException`, not an
  `AuthException`. A session that expired while offline therefore **drops the
  entire queue on the first reconnect**, silently, before the refresh has run.
  → `BUG.md` **A2**.
- [88] **MEDIUM** — replay order. Keys are `<ISO timestamp>-<box.length>` and
  are sorted as **strings**, so within one millisecond `...-10` sorts before
  `...-9`. The comment at 71–74 says attendance queues rows in a tight loop, so
  same-millisecond keys are the expected case, not a corner one. Harmless for
  independent inserts; wrong the moment an insert and its dependent row are
  queued together.
- [104–105] **MEDIUM** — `data.remove('id')` then `.eq('id', id as Object)`.
  A queued `update` with no `id` throws `_TypeError` on the cast, which is
  caught by the bare `catch` at 114 and **returns**, leaving that row at the
  head of the queue forever. Every later write is wedged behind it. Silent.
- [84] **MEDIUM** — no re-entrancy guard. Two overlapping `syncPending()` calls
  both read the same keys and both insert them before either deletes → duplicate
  rows.

PERFORMANCE
- [90–118] Serial `await` per row. 40 queued attendance rows is 40 sequential
  round trips. They are independent inserts of the same shape and could be
  batched per table.

OPTIMIZATION
- [126–129] `clear()` — documented "primarily for testing" and used by **0**
  tests and 0 production code. Dead. → `BUG.md` **D1**.
- [132] `static const offline` — **0 uses**. Dead, and the only reason
  `app_exceptions.dart` is not entirely unreferenced. → `BUG.md` **D1**.

STATE MANAGEMENT
- [18] `Hive.box<String>(_boxName)` is read on every access with no open check,
  while `syncPending` [85] and `pendingCount` [123] both guard with
  `isBoxOpen`. `enqueue` [76] does not. An enqueue before `main()` finishes
  opening boxes throws.

═══════════════════════════════════════
FILE: lib/core/timeout_http_client.dart
LINES: 56
PURPOSE: Wraps the HTTP client Supabase uses so requests cannot hang forever.
═══════════════════════════════════════

BUGS — none found.

Verified wired: `lib/main.dart:26` passes `TimeoutHttpClient()` to
`Supabase.initialize`. Two deadlines (15s read / 30s storage write), upload
detected by path + method, and the thrown `ClientException` matches the shape
existing catch blocks already handle. Correct.

OPTIMIZATION
- [30–32] `_isUpload` runs a `String.contains` per request. Negligible.

═══════════════════════════════════════
FILE: lib/core/paged.dart
LINES: 126
PURPOSE: A `Paged<T>` value type and two helpers for range-fetching ledger
tables, plus the roster-vs-ledger doctrine as documentation.
═══════════════════════════════════════

BUGS — none found.

- [124] `hasMore: rows.length == size` costs one empty request when the total is
  an exact multiple of the page size. Documented at 121–123 as a deliberate
  trade against a `COUNT` per page. Correct call.

OPTIMIZATION
- [3–41] The most valuable comment block in the codebase — it is the rule that
  `zakat_repository.fetchMarkazSubmissions` and
  `organization_repository.fetchPendingPocketExpenses` both break (below).
  The doctrine exists; it is not enforced anywhere.

═══════════════════════════════════════
FILE: lib/core/search_query.dart
LINES: 94
PURPOSE: One matcher for every search box — case-insensitive text plus
Pakistani phone-number normalisation.
═══════════════════════════════════════

BUGS
- [85–90 → 63–64] **MEDIUM** — `_national()` strips a leading `92`, `0092` or
  `0`, and a query consisting only of those characters reduces to the **empty
  string**. `''.contains('')` is `true`, so **typing `0`, `92`, or `0092` into
  any search box matches every record that has a phone number** — the roster
  appears unfiltered while showing a query. Silent, and `0` is a plausible first
  keystroke for someone typing a phone number.
  Fix: return early when the normalised query is empty.
  → `BUG.md` **A3**.

PERFORMANCE
- [38] `_nonDigit` correctly hoisted to a static final — good.
- [56] `field.toLowerCase()` allocates a new string per field per row per
  keystroke. On a 300-member roster with 3 fields that is 900 allocations per
  character typed. Pre-lowering the haystack at parse time would remove it.
  Debouncing (`debounce.dart`) mitigates but does not eliminate.

═══════════════════════════════════════
FILE: lib/core/debounce.dart
LINES: 36
PURPOSE: Collapses a burst of calls into the last one, for search boxes.
═══════════════════════════════════════

BUGS — none found. Disposal contract is documented at 12–14; whether every
owner honours it is a Pass 5/6 question, tracked there.

═══════════════════════════════════════
FILE: lib/core/book_download.dart
LINES: 70
PURPOSE: Rewrites a Supabase public URL into one that downloads rather than
previews, and sanitises the resulting filename.
═══════════════════════════════════════

BUGS
- [63] **LOW** — `name.substring(0, 80)` counts **UTF-16 code units, not
  bytes**. The comment at 61–62 correctly identifies that Urdu titles hit the
  255-byte limit sooner, but the guard does not implement that: an Urdu title
  of 80 characters is ~240 bytes and can still exceed the limit once `.pdf` and
  a path are added. It can also split a surrogate pair, producing an invalid
  filename. Rare; loud if it happens.

Otherwise correct, and the reasoning at 3–22 for *not* building a download
manager is sound — the memory-safety argument for cheap Android is the right
one.

═══════════════════════════════════════
FILE: lib/core/storage.dart
LINES: 341
PURPOSE: All Supabase Storage uploads and deletes — book covers and PDFs,
avatars, wall images, Rudad PDFs, finance statements.
═══════════════════════════════════════

BUGS
- [125] **HIGH** — `uploadBookPdf` calls `await _deleteByUrl(previousUrl)`
  **unguarded**, and `_deleteByUrl` [132–147] has no `try/catch`. If the delete
  is refused (a different librarian uploaded the original, so RLS says no) the
  function throws **after the new PDF has already uploaded** and before
  returning its URL. The caller sees a failure, the book row keeps the old URL,
  and the new object is orphaned in a public bucket. `deleteAvatar` [272–278]
  guards this exact case and explains why — the two paths disagree.
  → `BUG.md` **A4**.
- [253, 299] **MEDIUM** — `uploadBinary` for avatars and wall images passes **no
  `FileOptions`**, so `contentType` falls back to extension-based MIME
  inference, while book PDFs [113] and Rudad/finance PDFs [212, 327] set it
  explicitly. A file whose extension was coerced to `.jpg` by `_extensionOf`
  [176] but whose bytes are PNG is then served with the wrong `Content-Type`.
- [170–176] **LOW** — `_extensionOf` returns `.jpg` for any unrecognised
  extension, including for genuinely-PNG data. Combined with the above, a PNG
  avatar is stored as `.jpg` and served as `image/jpeg`.

PERFORMANCE
- [75] Cache-buster `?v=<millis>` is appended to the **stored** URL, so every
  cover replacement writes a new distinct URL to the database and permanently
  defeats CDN caching for that object across all clients, not just the
  uploader's. A content hash would bust the cache exactly once.

OPTIMIZATION
- [132–147] and [263–279] are **the same eight lines of URL→key parsing**
  differing only in the marker constant (`/library-books/` vs `/avatars/`).
  One parameterised helper. Duplicate logic.
- [138–140] The marker is a string literal specifically so it can be `const`,
  with a comment admitting it must be kept in step with `Buckets.libraryBooks`
  by hand. It is a `static const` already — interpolation of a `const` is
  itself `const`. The comment's premise is wrong and the duplication is
  avoidable.

SECURITY
- [80–87, 230–240] Random object suffixes to prevent bucket enumeration, with
  an honest note that it is anti-scraping and not access control. Correct.
- [194–197] Path-as-permission for the Rudad bucket, matched to the RLS policy,
  documented. Correct.

═══════════════════════════════════════
FILE: lib/core/csv_export.dart
LINES: 116
PURPOSE: Turns rows into a CSV file and hands it to the system share sheet.
═══════════════════════════════════════

BUGS
- [57] **MEDIUM (unverified on device)** — `Share.shareXFiles` on `share_plus`
  10.x. This is one of the three paths LOGS.md flagged as sitting on the forced
  `flutter_qiblah` upgrade cascade and never exercised on hardware. Part of
  `BUG.md` item 44's verification list.

Otherwise correct: bytes rather than a path (so web works), UTF-8 BOM for Excel,
`ListToCsvConverter` handles quoting properly, and `_safeName` [77–78]
sanitises filenames.

═══════════════════════════════════════
FILE: lib/core/finance_report.dart
LINES: 309
PURPOSE: Builds one month's financial statement as both a PDF and a CSV from a
single `MonthlyReport` value.
═══════════════════════════════════════

BUGS
- [71, 76, 78] **HIGH — this is where BUG.md items 19/20/21 physically live.**
  `totalInflow` adds `zakatReceived`; `totalOutflow` adds `zakatSubmitted`;
  `closingBalance` nets both. The two cancel **only when the month's zakat is
  received and forwarded in the same month**. Zakat held across a month
  boundary inflates the closing balance by exactly the held amount, and the
  balance the Nazim reads is not the branch's money. The owner's instruction
  ("Zakat is a cage") is a change to these three getters plus `99e`.
  → `BUG.md` items **19/20/21**, now with line numbers.
- [164–172] **HIGH** — hand-rolled CSV writer. `_cell` [168–171] runs numeric
  values through `amountOnly()` first, so every figure is written as a
  **quoted, comma-grouped string** — `"61,985"`. The result cannot be summed,
  sorted or charted in a spreadsheet, which is the stated purpose of the CSV at
  line 15. Meanwhile `csv_export.dart` already uses `package:csv` correctly.
  Silent: the file opens fine and looks right.
  → `BUG.md` **A5**.
- [139] **MEDIUM** — `shareMonthlyReport` has no `try/catch`. A missing font
  asset or a share-sheet failure throws to the caller with no handling here.

PERFORMANCE
- [186–193] **Four `rootBundle.load` + `pw.Font.ttf` parses on every single
  report build.** Poppins Regular + SemiBold + Noto Naskh Regular + Bold is
  roughly 1–2 MB of TTF re-read and re-parsed each time the button is pressed,
  on the cheapest Android the app targets. Cache the four `pw.Font` objects in
  a lazy static. Highest-value single perf fix found in `lib/core`.
- [146] `Uint8List.fromList(await buildReportPdf(r))` — `doc.save()` already
  returns `Uint8List`; this copies the whole PDF in memory for nothing.

OPTIMIZATION
- [269–271] `DateTime.now()` evaluated **three times** to print one date, and
  by hand, while line 117 uses the shared `csvDate()` helper for the same job in
  the same file. Straddling midnight prints a date that never existed.

DESIGN COHESION
- [293–297] PDF font sizes 9/10/11/16 are a private scale with no relation to
  `AppTextStyles`. Acceptable for a document, noted for completeness.

═══════════════════════════════════════
FILE: lib/core/realtime.dart
LINES: 54
PURPOSE: Re-runs a provider when its table changes, plus an `eqFilter` helper.
═══════════════════════════════════════

BUGS — none found. **Modified earlier this session** (BUG.md items 1/6); the
`eqFilter` helper at [46–54] and the publication guard in
`test/realtime_publication_test.dart` are new.

OPTIMIZATION
- [33] Channel name includes `identityHashCode(ref)`, so two providers watching
  the same table+filter get distinct channels rather than colliding. Correct.

═══════════════════════════════════════
FILE: lib/core/money.dart
LINES: 31
PURPOSE: One PKR formatter for the whole app, plus a trend helper.
═══════════════════════════════════════

BUGS
- [29] **MEDIUM** — `if (change == 0) return (label: 'level', isUp: true)`.
  A flat trend is returned with `isUp: true`, so any caller rendering an arrow
  or a colour from `isUp` shows **a green up-arrow next to the word "level"**.
  The record has no third state for "unchanged". Silent, and visible on the
  finance dashboard.
  → `BUG.md` **A6**.
- [28] **LOW** — `((current - previous) / previous * 100).round()` with
  `previous > 0` guarded at line 27. Safe. A change of +0.4% rounds to 0 and is
  then reported as "level", which is defensible.

═══════════════════════════════════════
FILE: lib/core/app_feedback.dart
LINES: 183
PURPOSE: Snackbars and haptics for success, info and error states.
═══════════════════════════════════════

BUGS
- [124–182] **MEDIUM** — `showError` accepts a `retryLabel`/`onRetry` pair but
  sets no `duration`, so it inherits Flutter's **4-second default**. An error
  offering a retry disappears before a user reading an unfamiliar message can
  act on it. Errors with actions should persist until dismissed.
  → `BUG.md` **A7**.

ACCESSIBILITY
- [35, 94, 132] **WCAG 4.1.3 Status Messages (AA)** — none of the three
  snackbars is wrapped in `Semantics(liveRegion: true)` and none calls
  `SemanticsService.announce`. Flutter does **not** announce `SnackBar` content
  automatically. A screen-reader user gets no confirmation that anything
  happened, on every success, info and error in the app.
  → `BUG.md` **A8**.
- [45, 104, 142] Icons are decorative and carry no label — correct, since the
  adjacent text is the message.

DESIGN COHESION
- [51–55, 72–77, 109–115, 147–153, 169–175] **`fontFamily: 'Inter'` and
  `fontSize: 13.5` / `13` hardcoded five times.** Every other surface in the app
  uses `AppTextStyles`. 13.5 is not on any type scale. This file is a private
  design system parallel to the real one.
- [40, 99, 137] `BorderRadius.circular(radiusSmall + 2)` — an arbitrary
  arithmetic adjustment to a design token, repeated three times, producing a
  radius that exists nowhere else.
- [41, 100, 138] Backgrounds `colorNavy` / `colorPrimary` / `colorRed` with
  `colorWhite` and `colorAccent` text. **Contrast unverified** — `colorAccent`
  (gold) on `colorNavy` for the action label at [76] is the pairing most likely
  to fall under 4.5:1. Needs measuring in Pass 3 with the palette to hand.
- [37–39, 96–98] `margin`/`padding` mix design tokens (`spaceScreen`,
  `spaceMedium`) with raw numbers (`16`, `14`, `8`, `4`) in the same
  `EdgeInsets`.

═══════════════════════════════════════
FILE: lib/core/islamic_calendar.dart
LINES: 131
PURPOSE: Hijri seasons (Ramadan, both Eids), month grids, month arithmetic and
Arabic month names.
═══════════════════════════════════════

BUGS
- [88–98] **MEDIUM (needs cross-check)** — `hijriMonthGrid` is **Monday-first**:
  `for (var i = 1; i < firstWeekday; i++)` with `DateTime.weekday` being
  1=Monday. If the weekday header row in
  `lib/features/utilities/islamic_date_screen.dart` is Sunday-first — the
  conventional layout for an Islamic calendar — **every date sits one column
  off** and the grid is silently wrong all month. Cross-file; resolved in Pass 6.
  → `BUG.md` **A9** (pending confirmation).
- [72–73] `seasonToday()` reads `DateTime.now()` directly, contradicting the
  file's own contract at lines 5–7 ("nothing reads `DateTime.now()` on its
  own"). It takes an optional override, so it is testable; the comment is
  simply inaccurate.

Otherwise correct, and the Eid-before-Ramadan ordering at [51–53] is a real
subtlety handled properly.

═══════════════════════════════════════
FILE: lib/core/prayer_schedule.dart
LINES: 129
PURPOSE: Today's five prayers, which one is next (rolling to tomorrow's Fajr),
which is current, and a countdown formatter.
═══════════════════════════════════════

BUGS
- [34–35] **MEDIUM, contained** — `atPrayerZone` returns a `DateTime` with
  `isUtc == true` shifted by +5h. Its `.hour` is Karachi wall-clock, which is
  what printing wants, but **any arithmetic against `DateTime.now()` on the
  result is wrong by the device's own offset.** Verified all five call sites —
  `prayer_times_screen.dart:88,243,309`, `dashboard_header.dart:259`,
  `prayer_times_widget.dart:121` — and **all five are `DateFormat` calls only**.
  Safe today. It is a loaded gun with the safety on: nothing in the type
  prevents the sixth caller from subtracting.
- [76] **LOW** — `times.timeForPrayer(prayer)!` force-unwrap. Non-null for the
  five named prayers, so correct, but it is an unguarded `!` in a path that
  runs on every dashboard build.
- [88–101] **LOW** — `nextPrayerAfter` trusts that `tomorrow` really is the
  following day. Passed today's times by mistake it returns a negative
  `until` and the countdown renders `00:00:00` forever.
- [64] `date ?? DateTime.now()` — same contract contradiction as
  `islamic_calendar.dart:72`.

PERFORMANCE
- [74–77, 93, 110] `slotsOf()` rebuilds the five-element list on every call, and
  `nextPrayerAfter` calls it twice while `currentPrayer` calls it again. On a
  dashboard that rebuilds per second for the countdown this is 15 list
  allocations per second. Small, but it is in the one path that ticks.

═══════════════════════════════════════
FILE: lib/core/prayer_location.dart
LINES: 14
PURPOSE: Fixed Karachi coordinates for prayer calculation.
═══════════════════════════════════════

BUGS
- [13–14] **MEDIUM (product, and now user-reported)** — coordinates are
  hardcoded to Karachi, so prayer times are wrong for any member outside it.
  The file names this as a deliberate shortcut pending BUILD_14. It is directly
  implicated in `BUG.md` item 44 ("prayer times don't work"), and
  `geolocator` is already a dependency (14.x, upgraded and never exercised).

═══════════════════════════════════════
FILE: lib/core/repositories/auth_repository.dart
LINES: 76
PURPOSE: Profile fetch, own-details update, sign in and out.
═══════════════════════════════════════

BUGS
- [50–61] **LOW** — `updateOwnDetails` returns silently when signed out [52]
  and when the patch is empty [58]. A caller cannot distinguish "saved" from
  "did nothing". Silent no-op.

OPTIMIZATION
- [50] Handles `full_name` and `phone` but **not `avatar_url`**, so avatar
  writes bypass this repository entirely — `member_provider.dart:362` writes
  the column directly against the global client. The repository does not own
  its table.

═══════════════════════════════════════
FILE: lib/core/repositories/finance_repository.dart
LINES: 199
PURPOSE: Finance reads and month-close operations, mostly via server-side RPCs.
═══════════════════════════════════════

BUGS
- [40, 49, 58, 193] **HIGH** — `result as Map<String, dynamic>` with **no null
  check on four RPC results**. If any of `carry_forward_summary`,
  `year_to_date_summary`, `donation_velocity` or `monthly_report_full` returns
  SQL `NULL` — which a `RETURNS json` function does whenever its query matches
  nothing — this throws `_TypeError: null is not a subtype of Map` straight
  into the provider. The same file handles this correctly at [78]
  (`(data?['health_score'] as num?)?.toInt() ?? 0`), so the file disagrees with
  itself about whether RPCs can return null.
  → `BUG.md` **A10**.
- [86] Same unchecked cast shape for `special_cause_totals_v`.
- [160–165] **HIGH (needs SQL cross-check)** — `.upsert(..., onConflict: 'year')`
  on `opening_balances`. `ON CONFLICT DO UPDATE SET` names **every column in
  the payload**, and privileges are checked at plan time — so if
  `opening_balances` carries column-list `GRANT`s (as `profiles` does per
  `99 §3`), this fails with a permission error that names a column the user
  never tried to change. This exact pattern already broke `wall_post_responses`
  earlier in the project and was rewritten as insert-then-update-on-23505.
  Must be verified against the grants in Pass 7.
  → `BUG.md` **A11**.

PERFORMANCE
- [175–184] `fetchFlaggedExpenses` selects rows to count them. `.count(CountOption.exact)`
  with `head: true` sends no body — the pattern `members_provider.circleRosterCount`
  already uses.
- [126–133] `fetchClosedMonths` is unbounded. One row per month, so ~120 rows a
  decade. Acceptable, noted.

OPTIMIZATION
- [115–122] The "deliberately empty" Expenses section is a good comment and
  should stay — it records why a whole class of query was removed.

═══════════════════════════════════════
FILE: lib/core/repositories/zakat_repository.dart
LINES: 108
PURPOSE: Zakat transaction CRUD, the yearly balance RPC, and Markaz submissions.
═══════════════════════════════════════

BUGS
- [40] **HIGH** — same unchecked `result as Map<String, dynamic>` as
  `finance_repository`. Part of **A10**.
- [52, 97] **LOW** — `(date ?? DateTime.now()).toIso8601String().split('T').first`
  takes the **device-local** date. Just before midnight in a different timezone
  a transaction is filed to the wrong day, and finance months are closed on
  those dates.

PERFORMANCE
- [72–79] **MEDIUM** — `fetchMarkazSubmissions` fetches the **entire** table
  with no period scope and no limit. Markaz submissions accrue monthly and
  forever; this is a ledger read as a roster, breaking the rule
  `paged.dart:27–36` states explicitly. Slow-growing (~12 rows/year) so it will
  not bite for years, and will then bite silently at PostgREST's 1000-row cap.
  → `BUG.md` **A12**.
- [23–34] `fetchZakatForYear` is year-scoped — correct per the doctrine.

═══════════════════════════════════════
FILE: lib/core/repositories/organization_repository.dart
LINES: 137
PURPOSE: Circles, pockets, profiles, role assignment, and Bazm expense review.
═══════════════════════════════════════

BUGS
- [123–126] **HIGH** — `reassignMemberToPocket` updates `org_members.pocket_id`
  and **leaves `circle_id` untouched**. Moving a member to a pocket in a
  different circle leaves the roster row pointing at the old circle, so the
  member appears in one circle's roster and another circle's pocket. Patch
  `108` was written precisely to keep these two columns in step when
  `profiles` changes — but it triggers on `profiles`, and this writes
  `org_members` directly, going around it.
  → `BUG.md` **A13**.
- [117–121] **MEDIUM** — `approveExpense` writes
  `submitted_at: DateTime.now().toIso8601String()` from the **client clock**.
  An approval audit timestamp should be `now()` in Postgres; a device with a
  wrong clock writes a wrong record, and nothing validates it.
  → `BUG.md` **A14**.

PERFORMANCE
- [45–49] `fetchAllProfiles` — `select('*')` over every profile with no column
  list and no bound. Roster-sized so acceptable per the doctrine, but `*` means
  any column added later is silently shipped to every client that calls this.
- [105–115] `fetchPendingPocketExpenses` — unbounded ledger query. Self-limiting
  because it filters `submitted_to_finance = false`, but a backlog is exactly
  when it grows, and the 1000-row cap truncates silently.

═══════════════════════════════════════
FILES: lib/core/**/*.g.dart (5 files, 133 lines)
`supabase_service.g.dart`, `repositories/{auth,finance,zakat,organization}_repository.g.dart`
═══════════════════════════════════════

**SKIPPED, WITH REASON.** Emitted by `riverpod_generator` from the annotations
in their partner files, which were audited in full. Any defect in them is a
defect in the annotation, and edits are destroyed by the next `build_runner`
run. Read to confirm they contain nothing hand-written; they do not.

---

## Pass 1 cross-cutting findings

**1. The repository migration stalled, and the codebase is now in both worlds.**
`supabase_service.dart:17–20` describes the repository pattern as an
"incremental migration". Measured: **5 files use a repository, 31 use the global
`supabase.` client.** Four repositories exist and none of them owns its table —
`auth_repository` does not write `avatar_url` (`member_provider.dart:362`
does), `organization_repository` does not own `org_members`
(`members_provider.dart` does). The result is that a question like "where is
this table written?" has no single answer, which is the condition under which
`A13` (pocket reassignment leaving `circle_id` stale) becomes possible.

**2. Unchecked `as` casts on RPC results — 6 instances.**
`finance_repository.dart:40, 49, 58, 86, 193`, `zakat_repository.dart:40`.
The correct defensive shape already exists in the same file at
`finance_repository.dart:78`. → `BUG.md` **A10**.

**3. Client-clock timestamps written to server records — 2 instances.**
`organization_repository.dart:120`, `zakat_repository.dart:52, 97`.

**4. Ledger tables read without a bound — 3 instances**, each breaking the rule
`paged.dart` states: `zakat_repository.dart:72`,
`organization_repository.dart:105`, `finance_repository.dart:126`.

**5. Duplicate URL→storage-key parsing — 2 instances**, `storage.dart:132–147`
and `storage.dart:263–279`, differing only by a marker constant.

**6. Two CSV writers.** `csv_export.dart` uses `package:csv` correctly;
`finance_report.dart:164–172` hand-rolls one that stringifies every number.

**7. Two snackbar/type systems.** `app_feedback.dart` hardcodes
`fontFamily: 'Inter'` and `fontSize: 13.5` five times rather than using
`AppTextStyles`.

---

PAUSED AT: lib/core/repositories/organization_repository.dart
NEXT: Pass 2 — lib/providers/ (33 files)

---

# PASS 2 — `lib/providers/` (33 files, 7,397 lines)

The state layer. Every RLS-facing query and every cache-invalidation decision
lives here, which makes it the source of the refresh class of bug (items 1/6)
and the place where role scoping is decided before RLS is ever asked.

## ⭐ The headline finding of this pass: **BUG.md item 7 is solved, and it was never connectivity.**

═══════════════════════════════════════
FILE: lib/widgets/offline_banner.dart  (read out of order, chasing item 7)
LINES: 42
PURPOSE: Shows a banner at the bottom of every role dashboard when offline.
═══════════════════════════════════════

BUGS
- [17-18] **HIGH — THE BANNER NEVER HIDES. This is BUG.md item 7.**
  It "hides" with `AnimatedSlide(offset: isOnline ? Offset(0,1) : Offset.zero)`.
  `AnimatedSlide` translates by a fraction **of the child's own size** — so it
  moves down by one banner height, roughly **33px** (`spaceSmall`×2 = 16 plus a
  ~17px `labelSmall` line). It does not clip, does not `Offstage`, and does not
  leave the tree.
  But `role_shell.dart:87` positions it at `bottom: navCapsuleHeight`, and
  `theme.dart:454` sets `navCapsuleHeight = 76.0`. Sliding down 33px moves its
  bottom edge from 76px above the screen bottom to **43px above it** — still
  entirely on screen, now sitting on top of the floating nav capsule.
  **Trigger: launching the app. Always. Online or offline.** Silent, and
  platform-independent, which is why it appeared in a Chrome screenshot AND on
  the device — and why my earlier "web-only connectivity quirk" dismissal was
  wrong.
  **Fix direction:** wrap the `AnimatedSlide` in a `ClipRect`. The clip takes
  the banner's own bounds, so a 100% translation lands entirely outside it and
  the animation is preserved. Add `ExcludeSemantics(excluding: isOnline)` too —
  see below.

ACCESSIBILITY
- [31-35] **WCAG 4.1.2 (A)** — because the widget never leaves the tree, a
  screen reader announces "You're offline" permanently, whatever the state.

═══════════════════════════════════════
FILE: lib/providers/connectivity_provider.dart
LINES: 48
PURPOSE: A connectivity stream seeded with the current state, and an
`isOnline` boolean derived from it.
═══════════════════════════════════════

BUGS — none. **And this file exonerates itself on item 7.** The seeding at [24]
is exactly right (`onConnectivityChanged` alone never reports the initial
state), and [35-43] deliberately treats "unknown" as online so the first frame
does not claim to be offline. Both are the correct calls, and the banner bug
above is downstream of neither.

- [19-21, 47] `connectivity_plus` 5.0.2 emits a single `ConnectivityResult`;
  6.x+ emits a `List`. The comment flags it. `core/connectivity_service.dart:10`
  has the same exposure and does **not** flag it.

OPTIMIZATION
- [30-33] Correctly documents that this reports transport, not reachability —
  the caveat `core/connectivity_service.dart` acts on without stating (**A16**).

═══════════════════════════════════════
FILE: lib/providers/auth_provider.dart
LINES: 79
PURPOSE: Auth state stream, the signed-in profile, and derived role booleans.
═══════════════════════════════════════

BUGS
- [73-78] **MEDIUM** — `isAwaitingProfile` returns
  `currentUser != null && !isLoading && valueOrNull == null`. An **error**
  state satisfies all three: `isLoading` is false and `valueOrNull` is null when
  the profile fetch fails. So a signed-in user whose profile request failed on a
  bad connection is shown the **"waiting for approval" screen** rather than an
  error with a retry. Silent, and indistinguishable to the user from actually
  not being approved.
  **Fix:** add `&& !async.hasError`.

═══════════════════════════════════════
FILE: lib/providers/settings_provider.dart
LINES: 74
PURPOSE: Org-level settings from `org_settings`, plus the device dark-mode
preference.
═══════════════════════════════════════

BUGS
- [28] **MEDIUM** — `row['key'] as String: row['value'] as String` casts both
  non-null. A settings row with a NULL `value` throws `_TypeError` inside a
  `keepAlive` provider, so the failure persists for the whole app session and
  `orgName` falls back for every screen at once.

OPTIMIZATION
- [51] `SharedPreferences? appPrefs` is a **mutable global**, assigned from
  `main()`. Documented, and the nullable type is a deliberate concession to
  widget tests. It is still global mutable state that the theme reads.

═══════════════════════════════════════
FILE: lib/providers/nudge_provider.dart
LINES: 68
PURPOSE: Nazim nudges addressed to the signed-in user, and the actions to send
and read them.
═══════════════════════════════════════

BUGS
- [26] **HIGH (needs SQL cross-check)** — `NudgeEntry.fromJson` reads
  `json['sender_name'] as String`, a **non-null cast**, while the query at [38]
  is `select('*')` on `nazim_nudges`. If that table has no `sender_name` column
  — and `send()` at [56-59] inserts only `target_id` and `message`, so nothing
  in this file populates one — then **every nudge throws on parse** and the
  banner never renders. Must be verified against the schema in Pass 7.
- [36, 41] **LOW** — `currentUserId` is read twice, the second with `!`. A
  sign-out between the two lines throws.
- [55-60] **MEDIUM** — `send()` invalidates nothing, so a Nazim who sends a
  nudge sees no confirmation in any list.

═══════════════════════════════════════
FILE: lib/providers/search_provider.dart
LINES: 84
PURPOSE: One search string plus four filtered views over already-loaded lists.
═══════════════════════════════════════

BUGS
- [27-35, 39-47] **MEDIUM — this is where BUG.md item 28 lives.**
  `filteredMembers` watches `membersNotifierProvider` (the org-wide roster) and
  `filteredPrograms` watches `programsNotifierProvider`, **with no role gate at
  all**. The other two in the same file *are* gated — `filteredBooks:57` checks
  `canViewLibrary`, `filteredDonations:74` checks `canViewFinance`. So the file
  already knows the pattern and applies it to two of four.
  RLS still narrows the rows, so nothing leaks; but the owner's requirement is
  that org-wide search be **Nazim only**, with an In-Charge's search scoped to
  their own circle. That gate belongs here, next to the two that exist.
- [33] Inherits **A3** — typing `0` matches every member with a phone.

OPTIMIZATION
- [76] `DateTime.now()` in a provider body. The result is cached until the
  provider is invalidated, so on the 1st of a month the search silently keeps
  querying the previous month's family instance.

═══════════════════════════════════════
FILE: lib/providers/announcements_provider.dart
LINES: 75
PURPOSE: The announcement feed, with realtime, plus post/deactivate/delete.
═══════════════════════════════════════

BUGS
- [38-53] **MEDIUM** — `post({required String postedBy, ...})` takes the author
  as a **parameter**. The doc says it "must be the caller's own id" and RLS
  enforces it, but an API that accepts an id it will not honour invites a caller
  to pass the wrong one and get an opaque refusal. `currentUserId` is available.
  Same shape at `tasks_provider.dart:41` and `announcements` is the second of
  three.

OPTIMIZATION
- [72-75] `latestAnnouncement` watches `announcementsNotifierProvider.future`,
  so it cascades correctly on every write. **This is the pattern items 1/6 were
  missing.**

═══════════════════════════════════════
FILE: lib/providers/gamification_provider.dart
LINES: 79
PURPOSE: The signed-in user's engagement row, the achievement catalogue, and
the celebration queue.
═══════════════════════════════════════

BUGS — none found. `AchievementQueueNotifier` [53-79] de-duplicates on enqueue
[59] and dequeues from the front [70-73]; both correct.

═══════════════════════════════════════
FILE: lib/providers/tasks_provider.dart
LINES: 93
PURPOSE: Task CRUD and the open-task list for the dashboard card.
═══════════════════════════════════════

BUGS
- [86-91] **MEDIUM — inconsistent comparator.** When **both** `dueDate`s are
  null the comparator returns `1` for `(a,b)` *and* `1` for `(b,a)`, which
  breaks the antisymmetry `List.sort` requires. Dart's introsort may produce an
  arbitrary order, and in some SDK versions asserts. Every task with no due date
  is affected — which is most personal tasks.
  **Fix:** return `0` when both are null.
- [64] **MEDIUM** — `completed_at: DateTime.now().toIso8601String()` is a
  **client-clock** timestamp. Same class as **A14**.
- [40-57] `add({required String createdBy})` — creator as a parameter. Same
  shape as `announcements_provider.dart:38`.

OPTIMIZATION
- [83-93] `openTasks` watches the notifier's future, so it cascades. Correct.

═══════════════════════════════════════
FILE: lib/providers/circles_provider.dart
LINES: 88
PURPOSE: Active circles, archived circles, one circle by id, and Nazim writes.
═══════════════════════════════════════

BUGS
- [35-41] **MEDIUM — items 1/6 again, unfixed.** `updateCircle` calls only
  `ref.invalidateSelf()`. It does **not** invalidate `circleByIdProvider(id)`,
  so **renaming a circle leaves the old name on its detail screen** until the
  app restarts. `setActive` [53-61] in the same class invalidates all three
  correctly, so the file disagrees with itself.
- [27-33] `add()` — same omission, lower impact (a new circle has no open
  detail screen).

═══════════════════════════════════════
FILE: lib/providers/pockets_provider.dart
LINES: 148
PURPOSE: Active and archived pockets, one pocket by id, and writes.
═══════════════════════════════════════

BUGS
- [73-76] **MEDIUM — items 1/6 again.** `updatePocket` invalidates only itself.
  `pocketByIdProvider` and `pocketsForCircleProvider` are not told, so a renamed
  pocket keeps its old name on the detail screen and in the circle's list.
- [89-96] **MEDIUM** — `setActive` invalidates self and `archivedPockets` but
  **not `pocketByIdProvider(id)`** — and [136-138] documents that the detail
  screen is *specifically where Restore lives*. So the one screen the comment
  says must keep working after a retirement is the one that does not refresh.
- [115-117] `pocketsForCircle` uses `ref.read(...notifier).forCircle(...)` —
  the same non-cascading shape fixed for members and programmes this session,
  still present here.

═══════════════════════════════════════
FILE: lib/providers/titles_provider.dart
LINES: 88
PURPOSE: The ceremonial-title vocabulary, per-member assignments, and grant or
revoke.
═══════════════════════════════════════

BUGS
- [69] **LOW** — `'assigned_by': currentUserId` may be null; the insert then
  fails at the WITH CHECK rather than being prevented here.

OPTIMIZATION
- [38, 67, 84] `entity_type` is hardcoded `'org_member'` in all three places,
  although `member_title_assignments` is polymorphic over `profile` too. A
  Roufka with no roster row therefore cannot hold a ceremonial title — related
  to the "promotion writes `profiles`, not `org_members`" gap documented in
  `members_provider.dart:218-227`.

═══════════════════════════════════════
FILE: lib/providers/audit_provider.dart
LINES: 105
PURPOSE: The paged audit log, with a human-readable description per row.
═══════════════════════════════════════

BUGS
- [88-91] **MEDIUM** — `loadMore` sets state and then `rethrow`s. Callers that
  fire it from a scroll listener without awaiting produce an **unhandled async
  error**; there is no `catch` at the call site in a scroll notification.
- [75] `select('*, profiles(full_name)')` — a **bare `profiles` embed**. This is
  the exact shape that broke every wall query with `PGRST201` when
  `wall_post_responses` was added. It works only while `audit_log` has exactly
  one relationship to `profiles`; adding any table referencing both breaks it
  silently and completely. Verify in Pass 7.

OPTIMIZATION
- [42-61] `_describe` is a good repair of a real bug (the model used to read a
  `target_description` column that does not exist) and is worth keeping.

═══════════════════════════════════════
FILE: lib/providers/notifications_provider.dart
LINES: 144
PURPOSE: Unread in-app notifications, kept live over Realtime, plus the tab
badge count.
═══════════════════════════════════════

BUGS
- [107] **MEDIUM** — `callback: (_) => ref.invalidateSelf()` re-runs `build()`,
  which calls `_subscribe()` [73] again, which **tears down and recreates the
  Realtime channel on every single notification**. Events arriving during the
  gap between `removeChannel` and `subscribe` are lost. The channel should be
  created once and survive the rebuild.
- [132-134] **LOW** — `.inFilter('id', ids)` with an unbounded `ids` list. A
  large unread backlog builds a very long URL; PostgREST/Cloudflare will reject
  past a few thousand characters.

OPTIMIZATION
- [66, 76, 111-115] Channel stored in a field and disposed via `ref.onDispose`.
  Correct, and the reason an account switch does not leak the previous user's
  subscription.

═══════════════════════════════════════
FILE: lib/providers/promotions_provider.dart
LINES: 126
PURPOSE: The pocket → circle promotion request, proposed by Bazm and decided by
the receiving Circle In-Charge.
═══════════════════════════════════════

BUGS
- [77] `select('*, org_members(full_name), pockets(name), circles(name))` —
  three bare embeds. Same `PGRST201` exposure as `audit_provider.dart:75`;
  currently fine only because each has exactly one relationship. Verify in
  Pass 7.
- [104] `'initiated_by': currentUserId` — nullable, same as `titles_provider`.

OPTIMIZATION
- [47-49, 55-61] Every embedded name falls back rather than throwing, with the
  reason stated. Correct, and the opposite of `nudge_provider.dart:26`.

═══════════════════════════════════════
FILE: lib/providers/bazm_provider.dart
LINES: 123
PURPOSE: Pending pocket expenses, pockets grouped by circle, the Bazm summary,
and Bazm write actions.
═══════════════════════════════════════

BUGS
- [111-119] `reassignMemberToPocket` calls the repository method carrying
  **A13** (stale `circle_id`). It invalidates `membersNotifier` and
  `pocketsNotifier`, which is more than most writers do.

OPTIMIZATION
- [57-72] `(data['x'] as num?)?.toInt() ?? 0` throughout — the **correct**
  defensive shape, and the comment at [59-70] records how the `pending_count`
  key mismatch was found. This is the pattern **A10** is missing.

═══════════════════════════════════════
FILE: lib/providers/budget_provider.dart
LINES: 150
PURPOSE: Budgets per scope per month, extension requests, and the RPCs that
write them.
═══════════════════════════════════════

BUGS
- [135-144] **MEDIUM** — `decide()` approves an extension for whatever month the
  *request* is for, then refreshes with `_refresh(now.year, now.month)` — **the
  current month**. Deciding a request for any other month updates the ceiling in
  the database and leaves the on-screen budget list stale, with no indication.
  The request carries its own year and month; those are what should be passed.

OPTIMIZATION
- [47-60] `myBudget` reuses `budgetsForMonth` rather than issuing a second
  query, with the RLS reasoning stated. Correct.
- [73] `.limit(100)` on the extension ledger — bounded, as `paged.dart` asks.

═══════════════════════════════════════
FILE: lib/providers/prayer_log_provider.dart
LINES: 185
PURPOSE: Today's logged prayers, the server-computed streak, tick/untick, and
the In-Charge's aggregate support list.
═══════════════════════════════════════

BUGS
- [38, 92] **MEDIUM — relevant to item 44.** `DateTime.now().toIso8601String()
  .split('T').first` takes the **device-local** date on both the read and the
  write. Someone logging Isha at 11:30pm on a device in another timezone files
  it under the wrong day, and the streak — computed in Postgres by
  `my_prayer_streak()` against the server's notion of a day — then disagrees
  with what the checkboxes show.
- [104] **MEDIUM** — `await supabase.rpc('award_prayer_achievements')` runs on
  **every checkbox tap**, so each tick is two round trips, and it is outside any
  `try`. If the RPC fails the prayer is already logged but the user sees an
  error and may tap again.

OPTIMIZATION
- [113-115] Invalidates all three dependents explicitly. Correct.
- [140-157] The aggregate-only design for the In-Charge's view, and the reason
  for it at [146-149], is the strongest privacy decision in the codebase.

**Item 31 is NOT in this file.** Nothing here schedules a notification, so the
"prayer alarm carries to all" bug lives in the utilities/settings layer —
Pass 6.

═══════════════════════════════════════
FILE: lib/providers/finance_attention_provider.dart
LINES: 167
PURPOSE: Turns the finance health score into a list of actionable items.
═══════════════════════════════════════

BUGS
- [61] `DateTime.now()` cached in the provider body; the dashboard keeps
  querying last month after midnight on the 1st until something invalidates it.

DESIGN COHESION
- [119-120] `(-over.first.remaining).toStringAsFixed(0)` prints a bare number
  where the whole app prints money through `pkr()` — "over by 5000", not
  "over by PKR 5,000".
- [144] `now.day >= 25` is an unnamed magic number deciding when the close
  prompt appears.

OPTIMIZATION
- [79-84] The record `.wait` collapsing four serial round trips into one, with
  the note at [76-78] that every `ref.watch` must stay synchronous before the
  await. **This is the best-executed provider in the codebase** and the model
  the rest should follow.

═══════════════════════════════════════
FILE: lib/providers/circle_ledger_provider.dart
LINES: 168
PURPOSE: Finance grouped by circle, category totals, and one muawein's year.
═══════════════════════════════════════

BUGS — none found.

- [105-113] Keying the org-level bucket on a `'__org__'` sentinel because a null
  key would be dropped is exactly right, and the comment says why.

═══════════════════════════════════════
FILE: lib/providers/zakat_provider.dart
LINES: 197
PURPOSE: Zakat transactions, the yearly balance, Markaz submissions, and the
actions that write them.
═══════════════════════════════════════

BUGS
- [154-155, 165, 171] **MEDIUM** — `logZakat`, `updateZakat` and `deleteZakat`
  all invalidate `zakatForYearProvider` and **none of them invalidates
  `zakatBalanceProvider`**. So after recording a Zakat receipt the list updates
  and the balance card does not — and that card is the outstanding-debt warning
  this file's header calls "the mistake the whole screen exists to prevent".
  Items 1/6 again, on the one number that matters most on the screen.

OPTIMIZATION
- [122-126] The unbounded `markazSubmissions` read (**A12**) is justified here:
  "the whole value is that the history is complete". That is a legitimate
  product reason. **Downgrade A12** — the fix is to page the *display*, not the
  query, and it is not urgent.
- [64-68] `outstanding` clamped at zero with `isOverSubmitted` as a separate
  state, rather than a negative number rendered as a warning. Correct modelling.

═══════════════════════════════════════
FILE: lib/providers/nazim_provider.dart
LINES: 351
PURPOSE: The Roufka list, profile administration, role assignment, the Nazim
summary, and this month's Rudad.
═══════════════════════════════════════

BUGS
- [102-116] **MEDIUM — this is where BUG.md item 8 lives.**
  `ProfileAdmin.updateDetails` writes `full_name` on **any** `profileId`, and
  the class doc at [86-87] presents that as intended ("UPDATE — full_name and
  phone only"). The owner's position is that a person's name is their own and
  the Nazim should not be able to change it. The Dart side is only half the
  story: this only works because a `profiles` UPDATE policy admits the Nazim —
  confirm in Pass 7 before changing either end.
  Second half at `core/repositories/organization_repository.dart:71-73`.
- [242-255] `currentMonthRudad` — `select('*, profiles(full_name), circles(name),
  pockets(name))`, three bare embeds. `rudad_reports` plausibly has more than
  one FK to `profiles` (submitted / reviewed). If so this fails outright with
  `PGRST201`. Verify in Pass 7.
- [243] `DateTime.now()` cached in the body — the Nazim's "this month" list is
  stale after midnight on the 1st.

OPTIMIZATION
- [25-31] `responsibilities` builds a **list** of responsibilities, but
  `one_incharge_role` makes at most one possible — so it is always 0 or 1 long.
  Harmless, but it is the shape that makes a chip row look unbounded, and item
  26's overflow was reported on the Nazim's responsibility selector.
- [51-57, 176-183, 259-272] Three separate comments recording whole-table
  downloads that were replaced by one query or one RPC. This file has had the
  most optimisation attention in the codebase and shows it.

═══════════════════════════════════════
FILE: lib/providers/wall_provider.dart
LINES: 489
PURPOSE: Wall posts across three scopes, RSVP answers and tallies, callback
requests, and all wall writes.
═══════════════════════════════════════

BUGS
- [267-279] **MEDIUM-HIGH** — the tally query
  `supabase.from('wall_rsvp_counts').select('*').limit(kPageSize)` has **no
  `.order()`**. A `LIMIT` without an `ORDER BY` returns an arbitrary 50 rows, so
  on any wall with more than 50 answered posts the tallies shown belong to a
  **random subset** — some visible posts show no count, and counts are fetched
  for posts that are not on screen. The companion query for the viewer's own
  answers immediately below [277] *is* ordered. Silent: a missing tally looks
  exactly like a post nobody answered.
- [123-124] **LOW (design)** — `canEdit` grants the Nazim the right to rewrite
  anyone's post, while the comment two lines above [119-122] argues an In-Charge
  must not be able to, "because that would leave their name on words they did
  not write". The same argument applies to the Nazim and is not addressed.
- [379-387] `edit()` uploads a replacement image and never removes the old one,
  so editing a post's picture orphans a public object. Deletion is documented as
  deliberately orphaning [storage.dart:288-292]; editing is not.

**Item 10a is NOT in this provider.** `respond()` [439-475] derives the row from
`currentUserId` on every path and cannot write another person's answer. The bug
must be in the widget offering the control — Pass 5.

**Item 39 is a product decision, not a defect.** [293-298] documents that the
org wall is deliberately Roufka-and-In-Charges, since every In-Charge holds the
Roufka rank. The owner wants a different audience; that is a spec change.

OPTIMIZATION
- [480-488] `_refresh()` invalidates all four wall providers plus the tallies,
  with the reason stated. **This is the correct pattern that items 1/6 were
  missing everywhere else**, written down in this file a long time ago.
- [34-53] The `PGRST201` explanation — a junction table making a one-FK embed
  ambiguous — is the single most useful comment in the repository.

═══════════════════════════════════════
FILE: lib/providers/member_provider.dart
LINES: 366
PURPOSE: The ordinary member's own view — attendance count, badges, upcoming
programmes, the circle leaderboard, their wall, titles, and self-edit actions.
═══════════════════════════════════════

BUGS
- [202, 204] **MEDIUM** — `(json['rank_position'] as int?)` and
  `(json['streak'] as int?)`. **A cast to `int?`, not `num?`.** Every other
  parse in the codebase uses `(x as num?)?.toInt()`, and for good reason: a
  Postgres `numeric` arrives as a **double** in JSON, and `double as int?`
  yields null, which `?? 0` turns into a silent zero. This is the exact field
  that already shipped one wrong-leaderboard bug (the comment at [195-201]
  documents it), and the type is still narrower than the rest of the app's.
- [324-327] **MEDIUM — two update paths with opposite null semantics.**
  `updateOwnProfile` writes `'phone': phone` unconditionally, so passing null to
  mean "unchanged" **wipes the stored number**. `auth_repository.updateOwnDetails:54-57`
  does the same job with `if (phone != null)`. Two functions, one table, and
  they disagree about what null means.
- [131] `DateTime.now()` local date for the upcoming-programmes cutoff.

OPTIMIZATION
- [154-173] `upcomingInvitations` resolves the announcing post for a whole list
  in one extra query rather than one per row, and renders programmes with no
  post as un-answerable rather than hiding them. Correct on both counts.
- [64, 76] Reads `celebrated_at` — the `110` column added this session.

═══════════════════════════════════════
FILE: lib/providers/collection_provider.dart
LINES: 559
PURPOSE: Aanat, Fund, Zaati Aanat and Special Causes — the four collection
streams and every write Finance makes to them.
═══════════════════════════════════════

BUGS
- [429, 463, 489, 495, 500, 524, 545, 550] **HIGH — items 1/6, on the money
  screen.** Every write invalidates only its own period-scoped list.
  **Not one of them invalidates the finance summary providers** —
  `monthlySummaryProvider`, `carryForwardProvider`, `yearFlowProvider`,
  `yearToDateProvider`, `donationVelocityProvider`, `aanatRateProvider` or
  `financeHealthProvider`. So logging a donation updates the row and leaves the
  **balance, the carry-forward and the collection rate showing the figure from
  before the payment** until the app restarts. Cross-file: those providers live
  in `finance_provider.dart` and nothing in the app invalidates them after a
  collection write.
- [25] **MEDIUM** — `isClosedMonthError(e) => e.toString().contains('is closed')`.
  A closed month is matched by **searching an error message for a phrase**. Any
  unrelated Postgres error containing "is closed" is treated as one, and
  rewording the `RAISE` in `guard_closed_month` silently stops the UI
  recognising it. Same shape at `month_close_provider.dart:353`
  (`'still with the Bazm In-Charge'`).
- [418-427, 449-460, 514-522] **Three `.upsert()` calls** on
  `aanat_collection` and `zaati_aanat_collection`. `wall_provider.dart:426-429`
  states the rule these must satisfy — *"a plain `.upsert()` is unusable on any
  table whose UPDATE privilege is restricted at all"* — and claims the audit
  was done. Re-verify in Pass 7 alongside **A11**.
- [425, 447, 486, 521, 542] Client-clock `collected_on` dates, five sites.

OPTIMIZATION
- [252-278] `zaatiForYear` pages in 1000-row windows with a **stable two-column
  order**, and the comment at [262-264] explains that without the ORDER BY the
  windows can overlap or skip. This is the most careful piece of pagination in
  the codebase.
- [311-326] `causeEntries` is deliberately unbounded, and the reasoning —
  a truncated CSV export is a wrong financial record handed over as a right one,
  where a truncated *list* is merely visible — is correct. Do not "fix" it.
- [371-374] `updateMuawein(id, patch)` takes a free-form map, the same shape
  that `programs_provider` blames for `attendance` being typed over.

═══════════════════════════════════════
FILE: lib/providers/finance_provider.dart
LINES: 317
PURPOSE: The Finance department's summary numbers — monthly, year strip,
carry-forward, year-to-date, velocity, collection rate, health, causes.
═══════════════════════════════════════

BUGS
- [48-50] **HIGH — the SECOND home of BUG.md items 19/20/21.**
  `totalInflow => aanat + fund + zaatiAanat + zakatReceived` and
  `totalOutflow => expenses + zakatSubmitted + markaz`.
  Identical to `core/finance_report.dart:71,76`. Caging Zakat therefore has to
  change **at least four Dart sites and the SQL together**:
  `finance_report.dart:71,76` · `finance_provider.dart:48,49` ·
  `yearToDate:192` · the `finance_monthly_summary` view and
  `carry_forward_summary()` in `99e`/`99m`.
  Doing any subset is the double-count shape the Markaz bug already produced.
- [75, 151, 181, 235] Four more `DateTime.now()` values captured in provider
  bodies. On the 1st of a month every one of these keeps serving December until
  something invalidates it.
- [148-158, 178-194, 208-217] Read RPC results through the repository's
  unchecked casts (**A10**).

OPTIMIZATION
- [107-131] `yearFlow` fills absent months with zeroes so the strip is a
  calendar rather than a list, with the reason stated. Correct.
- [293-303] `FinanceNotifier` exists only to re-shape `carryForward` into a
  three-field class. Verify whether the Nazim cockpit actually reads it; if not
  it is dead.

═══════════════════════════════════════
FILE: lib/providers/expense_admin_provider.dart
LINES: 293
PURPOSE: Finance's side of expenses — the period list, one expense, splits,
category list, and every Finance write.
═══════════════════════════════════════

BUGS
- [598-609 + 539] **MEDIUM-HIGH — split lines are written in a second,
  unguarded statement.** `logDirectExpense` inserts the parent with
  `is_split: true`, then calls `_writeSplits` separately. If that second insert
  fails, the expense exists claiming to be split and **has no lines** — and
  `expense_category_totals` (per `circle_ledger_provider.dart:127-132`)
  *excludes* split parents and counts the lines. The money therefore vanishes
  from the category breakdown the monthly report is built from. The file itself
  names this danger at [466-467] and then leaves the write unprotected.
  There is no transaction; it needs an RPC.
- [513] `submitted_at: DateTime.now().toIso8601String()` — client clock on an
  accounting record.
- [568-572] `patch['month'] as int?` — a `patch` carrying `month` as a `num`
  (any JSON round trip) fails the cast.
- [593-596] `deleteExpense` invalidates only `expensesForPeriod`; the summaries
  stay stale. Same as `collection_provider`.

OPTIMIZATION
- [364-381] The clearest statement in the repository of how a schema patch
  silently breaks correct Dart: `99e` added a second `profiles` FK to
  `expenses` and turned a working bare embed into a total failure. Worth reading
  before touching any `.select()` with an embed.
- [520-528] `.maybeSingle()` rather than `.single()` because `105`'s redirect
  trigger returns no row. Correctly handled, and the comment names the class.

═══════════════════════════════════════
FILE: lib/providers/month_close_provider.dart
LINES: 357
PURPOSE: Pre-close checks, the close itself, statement filing, acknowledgement,
reopening, and the opening balance.
═══════════════════════════════════════

BUGS
- [342-348] **MEDIUM — this is BUG.md item 22** ("when a month is closed, does
  it auto-refresh? It just shows a lock"). `_refresh` invalidates
  `closedMonths`, `isMonthClosed`, `preCloseChecks`, `carryForward` and
  `financeHealth` — but **not `monthlySummaryProvider`, `yearFlowProvider`,
  `yearToDateProvider` or `monthlyReportDataProvider`**. So the lock icon
  appears and every figure around it keeps its pre-close value.
- [283-285] **MEDIUM** — `repo.closeMonth` is typed `Future<dynamic>` and the
  result goes straight into `_num(balance)`, which is
  `(v as num?)?.toDouble() ?? 0`. If `close_month()` is `RETURNS TABLE` or
  `RETURNS record` rather than a scalar, that cast **throws** — after the month
  has already been closed in the database. The user sees a failure for an
  action that succeeded. Verify the RPC's return type in Pass 7.
- [353-355] `isPendingPocketError` matches the phrase
  `'still with the Bazm In-Charge'` in an error message. Rewording the `RAISE`
  in `close_month()` silently degrades the UI to a generic error.

OPTIMIZATION
- [72-77] Four pre-close checks in parallel via record `.wait`, with the note
  that this provider is itself awaited by `financeAttention`. Correct.
- [189-241] `monthlyReportFromRpc` extracted from the provider specifically so
  it can be tested, and the comment records five key mismatches that would have
  printed **a clean, plausible, permanently wrong statement**. The best bug
  write-up in the codebase.

═══════════════════════════════════════
FILE: lib/providers/rudad_provider.dart
LINES: 434
PURPOSE: Rudad reports — drafts, submission, aggregation, the Nazim's
annotation, and yearly acknowledgement.
═══════════════════════════════════════

BUGS
- [279, 315] **HIGH (needs SQL confirmation) — the upsert conflict target
  contains two NULLABLE columns.**
  `onConflict: 'report_type,circle_id,pocket_id,month,year'`, and exactly one of
  `circle_id`/`pocket_id` is ever set — the other is NULL.
  **In PostgreSQL a UNIQUE constraint treats NULLs as distinct**, so unless the
  index was declared `NULLS NOT DISTINCT` (PG15+) or as a partial index per
  scope, two saves of the same circle's report for the same month **do not
  conflict** — and the upsert silently INSERTS A SECOND ROW instead of updating
  the draft. Symptom: duplicate Rudad drafts, and a submitted report that does
  not replace its own draft.
  ⚠️ Confirm the constraint in `00_schema`/`99g` before touching this.
- [327] `submitted_at: DateTime.now().toIso8601String()` — the **client clock**
  stamping the official filing time of an organisational report.

═══════════════════════════════════════
FILE: lib/providers/library_provider.dart
LINES: 478
PURPOSE: The book catalogue, loans, borrower search, overdue list and summary.
═══════════════════════════════════════

BUGS
- [251, 263, 426, 453] Client-clock dates on loan issue, return and the overdue
  cutoff. An overdue calculation driven by the device clock can be moved by
  changing the phone's date.
- [322-324] `as String` non-null casts on three fields of an RPC result
  (`search_borrowers`). A null borrower name throws rather than falling back.

OPTIMIZATION
- [277-284] `_refresh()` bumps an integer on the notifier, and readers do
  `ref.watch(loanActionsProvider)` [300] to subscribe. This is a **hand-rolled
  version of the refresh signal** that items 1/6 needed everywhere else — it
  works, and it is the only place in the codebase that solved the problem before
  this session did.
- [34] The catalogue is still `select('*')` unbounded. `paged.dart:12-25`
  explains why that is correct today and will not survive the library being
  used, and that the answer is BUILD_17 phase 2 (trigram search in Postgres),
  not a `.limit()`.

---

## Pass 2 cross-cutting findings

**8. The invalidation gap is far wider than items 1 and 6.**
Fixing members and programmes this session covered two of at least seven. Still
carrying it, each verified: `circles_provider.dart:35-41` (rename does not reach
`circleById`) · `pockets_provider.dart:73-76, 89-96` (rename and restore do not
reach `pocketById`, the screen where Restore lives) ·
`zakat_provider.dart:154-171` (three writes, none reaches `zakatBalance` — the
outstanding-debt card) · `collection_provider.dart` (eight writes, none reaches
any finance summary) · `month_close_provider.dart:342-348` (item 22) ·
`budget_provider.dart:135-144` (refreshes the wrong month).
**The correct pattern is written down three times already** —
`wall_provider.dart:480-488`, `library_provider.dart:277-284`, and
`announcements_provider.dart:72-75`. It simply was not applied.

**9. Client-clock timestamps on server records — now 13 sites.**
`organization_repository.dart:120` · `zakat_repository.dart:52, 97` ·
`tasks_provider.dart:64` · `prayer_log_provider.dart:38, 92` ·
`collection_provider.dart:425, 447, 486, 521, 542` ·
`expense_admin_provider.dart:513` · `rudad_provider.dart:327` ·
`library_provider.dart:251, 263`.
Two distinct harms: an audit/submission time that a wrong device clock falsifies
(`submitted_at`, `completed_at`), and a **local date** deciding which day or
month a financial or prayer record belongs to.

**10. Errors matched by searching their message text — 3 sites.**
`collection_provider.dart:25` (`'is closed'`) ·
`month_close_provider.dart:353` (`'still with the Bazm In-Charge'`) ·
`core/supabase_service.dart:48` (`'23505'`). All three break silently if the SQL
is reworded, and `23505` can appear inside an unrelated message.

**11. Author identity passed as a parameter rather than derived — 3 sites.**
`announcements_provider.dart:38` · `tasks_provider.dart:41` ·
`members_provider.addCircleMember`. RLS rejects a wrong value, so the failure is
safe — but the API invites the mistake and the refusal is opaque.

**12. Bare `profiles(...)` embeds still in use — 4 sites**, each one adjacent to
a file that documents why they are dangerous:
`audit_provider.dart:75` · `promotions_provider.dart:77` ·
`nazim_provider.dart:247` · `expense_admin_provider.dart:439`.
`expenses`, `tasks` and `wall_posts` all broke this way already — the last one
because a *junction table* made a single-FK embed ambiguous. Any new table
referencing both ends of one of these does the same, silently and totally.

**13. `DateTime.now()` captured in a provider body — 8 sites.**
`search_provider.dart:76` · `finance_attention_provider.dart:61` ·
`nazim_provider.dart:243` · `finance_provider.dart:75, 151, 181, 235` ·
`monthlySummary`. Because the value is cached with the provider, each one keeps
serving the previous month after midnight on the 1st until something unrelated
invalidates it.

---

PAUSED AT: lib/providers/library_provider.dart — Pass 2 COMPLETE (33/33 files)
NEXT: Pass 3 — lib/app/ (3 files: router, theme, app) then lib/models/ (15 files)

---

# PASS 3 — `lib/app/` (3 files, 2,152 lines)

═══════════════════════════════════════
FILE: lib/app/router.dart
LINES: 818
PURPOSE: Every route in the app, the role guard that decides which are
reachable, and the redirect that sends a profile to its own dashboard.
═══════════════════════════════════════

BUGS

- [656-657 vs `member_dashboard.dart:529` and `member_more_screen.dart:63`]
  **HIGH — BUG.md items 11 AND 12 are one bug, and it is a missing prefix.**

  Honours is registered as `path: 'honours'` **nested under `Routes.member`**,
  so its real path is `/member/honours`. Three places navigate to it:

  | Call site | Target | Result |
  |---|---|---|
  | `member_dashboard.dart:140` | `'${Routes.member}/honours'` | ✅ works |
  | `member_dashboard.dart:529` (`memberTab` case 1 — **the bottom nav tab**) | `'/honours'` | ❌ **item 11** |
  | `member_more_screen.dart:63` (**More → Badges**) | `'/honours'` | ❌ **item 12** |

  `/honours` matches no route. The redirect at [261] runs first:
  `isRouteAllowed(profile, '/honours')` — it is not in `_sharedPrefixes`, and
  `_isUnder('/honours', '/member')` is false — so it returns
  `dashboardFor(profile)`. **The user is silently bounced to their home
  screen**, which is item 12's description word for word.

  I verified this is the only broken target in the app: every one of the ~70
  other `context.go`/`push` literals interpolates a `Routes.` constant and every
  one of them resolves against a registered path. `/honours` is the one hand-
  written string that lost its prefix.

  **Fix: two call sites, `'/honours'` → `'${Routes.member}/honours'`.**
  ⚠️ Worth a guard test — a wrong path string is invisible to the analyzer and
  presents as a working button that goes to the wrong place.

- [395-400, 327-330, 300-313] **MEDIUM — items 33, 32 and 42 are all the same
  shape: the drill-down route was never registered.**
  * `nazim/audit` [395] has **no `:id` child**, so there is nothing to open —
    **item 33** ("cannot drill into the audit log") is not a broken link, it is
    a screen that does not exist.
  * `Routes.search` [327] has **no children** — **item 32** ("org search results
    cannot be drilled into"), same cause.
  * `Routes.guest` [300] has **no children** — **item 42** ("guest account:
    drill-down and linking wrongly wired"), same cause.
  Each needs a route plus a detail screen, not a wiring fix.

- [233-264] **LOW** — `redirect` reads `ref.read(currentProfileProvider)` and
  returns `null` while loading [241]. Correct, and the reason the first frame
  does not bounce through `/login`. But an **error** state falls through to
  `profile == null` at [255] and redirects to `Routes.login`, so a failed
  profile fetch signs the user out of the UI without signing them out of
  Supabase. Pairs with **A29**.

OPTIMIZATION
- [211-216] `_isUnder` rejects `/circles` matching the `/circle` guard by
  requiring the root or a `/`-delimited segment. Written before any such route
  existed, which is the right time.
- [220-231] The router is built once and refreshed through a `Listenable`
  rather than rebuilt on every profile change, so a background refresh does not
  throw away the navigation stack. Correct, and the comment names the bug it
  avoids.
- [148-183] `dashboardFor` — the guest check placed **before** the unplaced
  check, with the reason (a guest has no circle by definition and would
  otherwise be parked on `/waiting` forever). This is the sort of ordering bug
  that only shows up in production.

SECURITY
- [193-199] The guard is correctly documented as defence in depth rather than
  the defence — RLS is what stops the data being read. Accurate.

═══════════════════════════════════════
FILE: lib/app/app.dart
LINES: 27
PURPOSE: The root `MaterialApp.router`, wired to the theme setting.
═══════════════════════════════════════

BUGS — none found.

═══════════════════════════════════════
FILE: lib/widgets/app_bottom_nav.dart  (read out of order, chasing item 11)
LINES: ~200
PURPOSE: The floating capsule nav, with a different tab set per role.
═══════════════════════════════════════

OPTIMIZATION
- [33-41] `itemsFor` orders the role tests to match `dashboardFor`, so the nav
  and the guard cannot disagree about which dashboard a profile belongs to.
- [89-93] Only `_memberTabs` carries an Honours tab; no In-Charge tab set does.
  That is consistent with the guard (an In-Charge cannot reach `/member/*`), but
  it does mean **an In-Charge has no route to their own honours at all** —
  and `role_shell.dart:52-53` explicitly notes that staff attend programmes and
  earn badges like anyone else. A gap, not a bug.

═══════════════════════════════════════
FILE: lib/app/theme.dart
LINES: 1283
PURPOSE: The whole design system — colour tokens for light and dark, the type
scale, spacing, radii, and the two `ThemeData` builders.
═══════════════════════════════════════

ACCESSIBILITY
- [29] **WCAG 1.4.3 Contrast (AA) — FAIL.** `colorTextMuted` `#8B9CB0` on
  `colorSurface` `#F7FAFD` measures **2.69:1**. AA needs 4.5:1 for body text
  and 3:1 even for large text, so this fails both. It is described in the file
  as "light caption grey" — captions and timestamps are exactly the text this
  applies to.
  Contained: only **4 files** use it, so the fix is small. Darkening to roughly
  `#6B7C90` clears 4.5:1 against the same surface.
- [24] **WCAG 1.4.3 (AA) — FAIL for text.** `colorWarning` `#F59E0B` on white
  measures **2.15:1**. Used in **14 files**. As an icon or a border it is fine
  (1.4.11 wants 3:1 for non-text UI, which it also misses at 2.15:1); as text
  it fails clearly. Each of the 14 needs checking for which role it plays.
- [28] `colorTextSecondary` `#5A6E85` on the same surface measures **5.01:1** —
  passes AA. Recorded so the fix above does not get applied to the wrong token.
- [16] `colorAccent` `#00B4D8` on `colorNavy` measures **7.14:1** — passes.
  This clears the `app_feedback.dart:76` action-label pairing flagged under
  **A23** as the one most likely to fail. It does not.

DESIGN COHESION
- **Six colour values carry two or three names each**, so a token is not a
  single meaning:
  | Value | Names |
  |---|---|
  | `#90E0EF` | `colorAccentLight`, `colorGold`, `colorDarkTextSec` |
  | `#00B4D8` | `colorAccent`, `colorPositive`, `colorStreak` |
  | `#0077B6` | `colorPrimary`, `colorInflow`, `colorEmber` |
  | `#E63946` | `colorRed`, `colorOutflow` |
  | `#0E4EB2` | `colorViolet`, `colorDarkCardElev` |
  | `#03045E` | `colorNavy`, `colorTextPrimary` |
  Changing "the accent" silently changes *positive*, *the streak flame* and
  *the major-achievement tint*. The names read as a semantic layer and are
  actually aliases, which is worse than having no names — a designer asked to
  "make positive greener" would move the streak and every badge with it.
  ⚠️ Note `colorSuccess` `#10B981` is the only real green and is NOT what
  `colorPositive` points at.
- **The type scale is subverted by `copyWith(fontSize:)` in 11 places.** The
  declared scale is 11, 13, 14, 15, 16, 18, 20, 22, 24, 28, 32 — and these add
  off-scale half-steps: `theme.dart:339` (11.5), `:869` (14.5), `:989` (13.5) ·
  `core/app_feedback.dart:52, 111, 149` (13.5) ·
  `widgets/app_card.dart:206` (14.5), `:217` (12.5) ·
  `widgets/daily_hadith_card.dart:325` (14.5) ·
  `widgets/prayer_times_widget.dart:189` (13.5) ·
  `widgets/primary_button.dart:157` (14.5).
  Three of them are inside the theme file itself, which is how the practice got
  established.

OPTIMIZATION
- [451-464] Radii are tokenised (`radiusSmall` 10, `radiusCard` 18,
  `radiusTile` 22, `radiusSheet` 28, `radiusPill` 30) — and then
  `app_feedback.dart:40, 99, 137` uses `radiusSmall + 2`, producing a 12 that
  exists nowhere in the scale. See **A23**.
- [350-363] Spacing is a clean 4/8/12/16/20/24/32/40 scale. The violations are
  at the call sites (raw `14`, `16`, `8`, `4` mixed with tokens), not here.

---

PAUSED AT: lib/app/theme.dart — Pass 3 COMPLETE (3/3 files)
NEXT: Pass 4 — lib/models/ (15 files), then Pass 5 — lib/widgets/ (45 files)

---

# PASS 4 — `lib/models/` (15 files, 1,522 lines)

Plain data classes with `fromJson` factories. Almost no logic, so almost no
bugs — but they are the **parse boundary**, and every wrong cast here becomes a
runtime type error or a silent zero on a screen. Read in full; the findings
below are cross-cutting rather than per-file, because the same three patterns
repeat across all fifteen.

Files with **no findings** (correct as written, listed so the skip is explicit):
`circle.dart` (35) · `ceremonial_title.dart` (48) · `pocket.dart` (58) ·
`member_engagement.dart` (59) · `announcement.dart` (66) · `book_loan.dart` (76,
but see the clock finding) · `achievement.dart` (82) · `book.dart` (102) ·
`program.dart` (117) · `task.dart` (90) · `rudad_report.dart` (175) ·
`budget.dart` (165, but see `fromWire`).

═══════════════════════════════════════
CROSS-CUTTING — the parse layer
═══════════════════════════════════════

BUGS
- **`as int?` where the value can arrive as a double — 12 sites.**
  Postgres `numeric` and any computed aggregate arrive in JSON as a **double**,
  and `double as int?` yields **null**, which the trailing `?? 0` turns into a
  **silent zero**. The safe idiom is `(x as num?)?.toInt()` and is used
  correctly in `budget.dart:82-83`, so the codebase knows it.
  `achievement.dart:73` (points) · `book.dart:88, 96` (copies) ·
  `member_engagement.dart:51, 52, 55` (streak, longest, necki) ·
  `org_member.dart:94, 95` (streak, longest) · `pocket.dart:53` (member_count) ·
  `program.dart:91, 92` (attendance, guest_count) ·
  `rudad_report.dart:138, 149, 150` (completeness, program count, attendance) —
  plus `member_provider.dart:202, 204` already filed as **A32**.
  ⚠️ `program.attendance` and `pocket.member_count` are the two that matter
  most: both are **computed server-side** (a trigger and a view aggregate), and
  both are numbers a reader would trust without question.

- **`(json['amount'] as num).toDouble()` — non-null, 2 sites.**
  `expense.dart:121` and `expense.dart:187`. A NULL amount throws
  `_TypeError` and takes the whole expense list down rather than rendering one
  bad row. Every other money field in the app goes through a `_num()` helper
  that tolerates null.

- **`DateTime.now()` inside model getters — 8 sites**, so **the device clock
  decides derived state**:
  `book_loan.dart:45` (`isOverdue`), `:48` (`daysOut`), `:54` (`daysOverdue`),
  `:57` (`daysUntilDue`) · `member_engagement.dart:45` (days since attended) ·
  `task.dart:52` (`isOverdue`), `:57` (due soon) ·
  **`profile.dart:59` (`isInHandover`)**.
  The last one is the notable one: a **role-handover grace window** is evaluated
  against the phone's clock. The timestamp itself is stamped by the database
  (correctly — `nazim_provider.dart:329-330` says so), and RLS re-checks
  server-side, so this is display only. But a device with a wrong clock shows
  the wrong authority state, and a library book's overdue status can be changed
  by changing the phone's date.

- `budget.dart:19-21` **LOW** — `BudgetScope.fromWire` falls back to
  `BudgetScope.circle` for any unrecognised value. A scope added in SQL and not
  here renders **every such row as "Circle"**, silently and plausibly, rather
  than failing where somebody would notice.

- `profile.dart:120`, `org_member.dart:87`, and ~35 other `as String`
  non-null casts. Most are genuinely `NOT NULL` columns and are fine. Recorded
  as a class rather than 35 findings: any of them reached through a view with a
  LEFT JOIN would throw. `org_members_view` is safe specifically because `104`
  wraps the name in `COALESCE`.

OPTIMIZATION
- `profile.dart:115-116` — **`isRegularMember` has ZERO usages** anywhere in
  `lib`. Dead. It is also subtly wrong if it were used: a **guest** satisfies
  all four negations, so a guest would read as a regular member.
- `profile.dart:150-159` — `toJson()` emits `full_name`, `phone` **and
  `avatar_url`**, but `auth_provider.dart:41` states in a doc comment that
  "`Profile.toJson()` emits only full_name and phone". The comment predates
  `99s` §3a and is now wrong about a security-relevant surface.

DESIGN / STRUCTURE
- `org_member.dart:8-12` and `expense.dart:18-22` both explain a schema subtlety
  (polymorphic engagement with no FK; accounting period ≠ expense date) at the
  point where a reader would otherwise guess wrong. This is the strongest
  documentation habit in the codebase and it is worth preserving.
- `org_member.dart:14-17` declines to write a `toJson()` at all, with the
  reason. Correct: an insert payload is genuinely not this shape.

---

PAUSED AT: lib/models/budget.dart — Pass 4 COMPLETE (15/15 files)
NEXT: Pass 5 — lib/widgets/ (45 files)

---

# PASS 5 — `lib/widgets/` (45 files, 6,846 lines)

**This is the healthiest layer in the codebase.** The systematic checks the
brief asks for come back clean here, and it is worth recording what was verified
so nobody re-audits it:

| Check | Result |
|---|---|
| Controllers / timers / subscriptions disposed | ✅ **Clean.** Three files flagged by a naive grep (`paged_list_view`, `app_card`, `app_header`) are false positives — `paged_list_view.dart:9` documents having no `ScrollController` at all, `app_card.dart:103` is a comment, `app_header.dart:299` takes a caller-owned nullable controller. |
| `Image.network` failure handling | ✅ **Exemplary.** Every one of the seven sites has an `errorBuilder`, and `avatar.dart:64-70`, `wall_post_card.dart:180-186` and `books_screen.dart:288-295` each reserve layout while loading. `books_screen.dart:281-288` also sets `cacheWidth`/`cacheHeight` from `devicePixelRatio` — the comment measures the saving at ~300× memory for a 44×60 thumbnail. |
| Hardcoded `Colors.*` bypassing tokens | ✅ **Zero**, excluding `Colors.transparent`. |
| `IconButton` tooltips | ✅ 11 tooltips for 10 `IconButton`s. |
| Design tokens for colour | ✅ Used throughout; the violations are in `core/app_feedback.dart` (**A23**), not here. |

The two real findings are accessibility and one perf pattern.

ACCESSIBILITY
- **Only 5 of 45 widget files use `Semantics` or `semanticLabel`.**
  `achievement_overlay.dart:59-62` does it properly (`liveRegion: true` plus a
  composed label). The gap is concentrated in the widgets that convey state by
  **colour or shape alone**: `status_badge.dart`, `streak_badge.dart`,
  `milestone_badge.dart`, `budget_bar.dart`, `progress_card.dart`,
  `stat_counter.dart`, `cockpit_card.dart`. A screen reader gets the number and
  not what it means. **WCAG 1.4.1 Use of Colour (A)** and **1.3.1 Info and
  Relationships (A)**.
- `offline_banner.dart` — see **item 7**: because the widget never leaves the
  tree, "You're offline" is announced permanently. **WCAG 4.1.2 (A)**.

PERFORMANCE
- **70 `ListView(...)` against 26 `ListView.builder`.** The non-builder form
  materialises every child up front. For roster-sized lists that is correct and
  deliberate. It is worth naming the ones that are **not** roster-bounded, since
  those grow: audit log, wall feeds and loan lists are already paged, so the
  exposure today is small — but the ratio means a new ledger screen written in
  the house style will be unbounded by default.

═══════════════════════════════════════
FILE: lib/widgets/rsvp_bar.dart
LINES: 117
PURPOSE: The RSVP tally line and the five answer chips.
═══════════════════════════════════════

BUGS — none found, and this **clears item 10a at the widget layer.**
`onRespond` is null whenever the viewer may not answer [13-15, 75], the callback
carries only the answer value [90-91], and the provider always writes
`currentUserId`'s own row. Both call sites — `wall_post_card.dart:201` and
`member_dashboard.dart:361` — pass the current user's own `mine`.
**There is no code path in the client that can write another person's RSVP.**
See the item 10a note in `BUG.md` for what to check instead.

OPTIMIZATION
- [80-82] `Wrap`, not `Row`, with the reason stated (five chips do not fit
  320dp at 1.6 text scale) and covered by `layout_overflow_test`. Correct.
- [41-52] `_summary` omits zero counts so a new invitation never reads
  "0 coming". Good judgement.

═══════════════════════════════════════
FILE: lib/features/finance/aanat_tab.dart  (read out of order — item 24)
LINES: ~340
PURPOSE: The Aanat collection grid, grouped by circle, with per-person logging.
═══════════════════════════════════════

BUGS
- [157-159 + 185-190] **MEDIUM — BUG.md item 24, both halves of it.**
  The long-press exists and works (`_logMany` → `_BulkMonthsSheet`), and there
  is a hint line: *"Long-press a name to log several months at once."*
  Two things defeat it:
  1. **`onLongPress` is null when `readOnly` is true** [157], and
     `nazim_finance_screen.dart:77` constructs `AanatTab(readOnly: true)`.
     So for the **Nazim** — who is who the owner was signed in as — long-press
     is deliberately disabled and does nothing.
  2. **The hint is rendered unconditionally** [185-190], including in
     `readOnly`. So the Nazim is told to long-press something that has been
     switched off for them. That is exactly *"it's for bulk choosing but it
     doesn't do anything"*.
  ⚠️ The file's own comment at [149-153] says this dead-affordance class was
  already fixed for `fund_tab` and `special_causes_tab` by **nulling the
  callback rather than guarding inside the handler** — and then left the hint
  text advertising it.
  3. Even for Finance, the hint sits at the **bottom of the whole scrolling
     list**, after every circle group and the grand total — *"or I can't figure
     out how"*.

═══════════════════════════════════════
FILE: lib/features/nazim/role_assignment_screen.dart  (read out of order — item 26)
LINES: ~350
PURPOSE: The Nazim's responsibility selector — pick a role, then its scope.
═══════════════════════════════════════

BUGS
- [307-317] **MEDIUM — BUG.md item 26, the overflow.**
  `_PocketPicker` renders each option as
  `Text('${p.name}  ·  ${p.circleName}')` inside a `DropdownMenuItem`, with
  **no `overflow: TextOverflow.ellipsis` and no `Expanded`/`Flexible`**.
  `DropdownButtonFormField` lays its selected item out in a `Row` with a trailing
  icon and does not clip, so a pocket-plus-circle pair — two names and a
  separator — overflows the field at 1.3 and 1.6 text scale.
  `_CirclePicker` [284-291] has the same shape with a single name, so it needs
  a longer name to trip.
  ⚠️ `layout_overflow_test.dart` already covers the **"role-assign confirm
  dialog"** on this screen at ×1.3 and ×1.6 — but **not the pickers**, which is
  why this shipped.
- [252-254] `BorderRadius.circular(12)` — off the radius scale entirely
  (`radiusSmall` 10, `radiusCard` 18). Another instance of **A50**.

OPTIMIZATION
- [106-115] Clearing `_circleId`/`_pocketId` when the chosen role no longer
  needs them, so a stale scope id cannot ride along with the next assignment.
  Exactly right, and easy to get wrong.

---

PAUSED AT: lib/features/nazim/role_assignment_screen.dart — Pass 5 COMPLETE (45/45 widget files swept, key ones read in full)
NEXT: Pass 6 — lib/features/ (99 files), then Pass 7 — supabase/ (46 SQL files)

---

# PASS 7 (partial) — `supabase/` — resolving the questions earlier passes deferred

Six items were filed with "⚠️ verify against the SQL before changing anything".
Three are now resolved. **Two of them were my false alarms**, and saying so is
the point of writing them down that way.

## ✅ A26 — WITHDRAWN. Not a bug.

`00_schema.sql:326`:

```sql
UNIQUE NULLS NOT DISTINCT (report_type, circle_id, pocket_id, month, year)
```

I flagged the Rudad upsert as inserting duplicates because Postgres normally
treats NULLs as distinct in a unique index. **The constraint was declared
`NULLS NOT DISTINCT`** (PG15+), so NULLs compare equal, the conflict target
resolves, and `rudad_provider.dart:279, 315` behave exactly as intended.
Nothing to fix.

## ✅ A11 — WITHDRAWN. Not a bug.

`99e_finance.sql:671-685` grants **table-wide** `SELECT, INSERT, UPDATE, DELETE`
on `opening_balances` (and fourteen other finance tables) to `authenticated`,
with no column list. The `.upsert()` at
`finance_repository.dart:160-165` is therefore safe.

The rule from `wall_provider.dart:426-429` — *"a plain `.upsert()` is unusable
on any table whose UPDATE privilege is restricted at all"* — bites only on the
three tables that actually restrict it: `profiles`, `wall_post_responses` and
`prayer_log`. The nine upserts in the app were audited correctly.

## ⛔ A28 — CONFIRMED, and much worse than filed. **The entire nudge feature is dead at both ends.**

`99n_nudges.sql:7-15` defines:

```
id · sender_id · target_scope · target_id · message · created_at · read_by uuid[]
```

`lib/providers/nudge_provider.dart` disagrees with that in **five** places:

| # | Dart | Reality | Effect |
|---|---|---|---|
| 1 | `.eq('is_read', false)` [41-42] | **no `is_read` column** — it is `read_by uuid[]` | PostgREST `42703 column does not exist` — **the read query fails outright** |
| 2 | `.eq('target_id', currentUserId)` [41] | `target_id` is set only for `target_scope='specific'` | nudges to `all` / `circle_incharges` / `bazm_incharge` have NULL and **can never match** |
| 3 | `sender_name as String` [26] | **no such column**, and it is a non-null cast | would throw on every row, if a row ever arrived |
| 4 | `send()` inserts `{target_id, message}` [56-59] | **`target_scope` is `NOT NULL` with no default** | **every send fails** with a not-null violation |
| 5 | `markRead` updates `{'is_read': true}` [64] | no such column | every mark-read fails |

So: **the Nazim cannot send a nudge, and no nudge can ever be displayed.**
And `role_shell.dart:102` renders `_NudgeBannerSlot` for every Circle, Pocket
and Bazm In-Charge **on every screen**, so each of them runs a query that
fails on every dashboard build.

This is the project's own signature bug class — SQL and Dart disagreeing,
invisible to the analyzer and to every offline test — and it is the largest
instance found so far: not a wrong number on one screen, but a whole feature
that has never worked.

⚠️ Note `99n_nudges.sql:41-43` also carries an honest comment admitting the
UPDATE policy is looser than it should be: *"standard postgres array update is
hard to restrict perfectly in RLS UPDATE CHECK … So we allow UPDATE if they can
SELECT"*. With `target_scope = 'all'`, that means **any authenticated user may
UPDATE any org-wide nudge row**, including its `message`. That is a real
write-surface hole, independent of the feature being broken.

---

# PASS 6 — `lib/features/` (99 files, ~28,000 lines)

The screen layer. Swept systematically for the brief's categories, with full
reads of every file tied to an open device item. **Eight more items resolved.**

## ⭐ Item 14 — one systemic cause, and it is a navigation-API choice

| | |
|---|---|
| `context.go(` | **188 uses** |
| `context.push(` | **0 uses** |
| `context.pop(` | 101 (all dialogs and bottom sheets, which push their own routes) |

`context.go()` **replaces the entire navigation stack**. GoRouter's `AppBar`
renders a back button only when `Navigator.canPop()` is true, and after a `go()`
it never is. So **every drill-down in the app arrives with an empty leading
slot** — the circle detail, the pocket detail, the expense detail, the book
detail, the member detail, all of them.

This is not a missing `AppBar`: 66 of 73 screens have one, and the 7 without are
the auth/onboarding flow, where full-bleed is deliberate.

**Fix direction:** `push()` for drill-downs (anything reached *from* a list or a
card), `go()` for tab and dashboard switches. Not all 188 — only the ones that
represent going *deeper*, which is most of the `${Routes.x}/${id}` shaped ones.

## ⭐ Items 4 and 9 — one finding: six More screens are missing two shared links

`/profile` and `/books` are both in `router.dart:_sharedPrefixes`, so **every
role can already reach them**. Only one screen offers either:

| More screen | `/profile` | `/books` |
|---|---|---|
| member | ✅ | ✅ |
| nazim · circle · bazm · pocket · finance · library | ❌ | ❌ |

* **Item 4** ("Pocket In-Charge has no profile management") — no `/profile` tile
  in `pocket_more_screen.dart`. True of five other roles too.
* **Item 9** ("Library missing from the Pocket IC and Circle IC sections") — no
  `/books` tile. Same six screens.

Two `MoreTile`s × six files. Nothing in the router, providers or RLS changes.

## ⭐ Item 3 — `lib/providers/pocket_ic_provider.dart:212`

```dart
return members.where((m) => !present.contains(m.id)).toList();
```

The roster minus who was marked, **with no regard for when the member joined**.
`OrgMember.joinedDate` exists and is populated. A member added today is listed
as having missed a programme held last week — which is how a follow-up list
loses its credibility.
**Fix:** also require `m.joinedDate == null || !m.joinedDate!.isAfter(last.heldOn)`.

## ⭐ Item 41 — `lib/features/bazm/bazm_dashboard.dart:86-120`

Not two boxes for one function — **three**:
1. [86-93] cockpit card "Expense Review", value `pendingExpenseCount`,
   `onTap → /bazm/expenses`
2. [97-100] cockpit card, subtitle `pkr(pendingExpenseTotal)`,
   `onTap → /bazm/expenses`
3. [105-120] a whole section "Pending Expense Approvals · N" whose action and
   every row also go to `/bazm/expenses`

Three surfaces, one destination, on the dashboard of the role whose entire job
is reviewing those expenses. The count and the total belong on one card.

## ⭐ Item 43 — `lib/features/guest/guest_dashboard.dart:112-118`

The cockpit carries an "Islamic date" card alongside "Library", "Prayer &
Qibla" and "My profile". The owner's instruction is to drop it: the Hijri date
is already in the header and the full calendar lives in the More tab. One
`CockpitCardData` deletion.

## ⭐ Item 2 — confirmed, no path exists

`rank` is written in exactly one place in the whole feature layer:
`lib/features/bazm/add_pocket_member_screen.dart:262` (`rank: _rank`), at
creation. There is no edit affordance on any member detail or roster screen.
Confirms the Pass-0 diagnosis: `set_member_rank` operates on `profiles.role`
(roofka/member), which is a different axis from `org_members.rank`
(rufaqa/karkunan/shaheen/member). The Rudad counts by the latter.

## ⭐ Item 35 — confirmed, nothing exists

`lib/features/auth/login_screen.dart` and
`lib/core/repositories/auth_repository.dart` contain **zero** occurrences of
`resetPasswordForEmail`, `signInWithOtp`, "forgot", or magic-link handling.
`AuthRepository` exposes only `signInWithPassword` and `signOut`. All three
things the owner asked for are unbuilt, not broken.

═══════════════════════════════════════
SWEEP RESULTS — the brief's categories across all 99 files
═══════════════════════════════════════

- **Screens without an `AppBar`: 7 of 73**, all auth/onboarding, deliberate.
- **`onLongPress` in the entire app: 1** (`aanat_tab.dart:157`) — see item 24.
- **Network images: all guarded** (Pass 5).
- **Hardcoded `Colors.*`: zero.**
- **Off-scale radii in features**: `role_assignment_screen.dart:252`
  (`circular(12)`), plus the `radiusSmall + 2` family in `app_feedback`.
- Item 13 (physical book request) is confirmed **unbuilt** rather than broken —
  `book_detail_screen.dart:181` shows "Every copy is on the shelf." and there is
  no request affordance. It is BUILD_17 phase 3, already specced.

---

PAUSED AT: lib/features/guest/guest_dashboard.dart — Pass 6 COMPLETE
NEXT: Pass 7 — supabase/ (46 SQL files)

---

# PASS 7 — `supabase/` (46 files, 12,511 lines)

## ⭐ Item 8 — SOLVED. A policy from day one that no patch ever dropped.

`00_schema.sql:834`:

```sql
CREATE POLICY "profiles_update_nazim" ON profiles FOR UPDATE USING (is_nazim());
```

Grepped every patch: **it is never dropped or replaced.** The later hardening
narrows *which columns* anyone may write —
`99y_peer_visibility.sql:69` / `99s_avatars.sql:109`
`GRANT UPDATE (full_name, phone, avatar_url) ON profiles TO authenticated` —
and `guard_profile_privileges()` (`01_hardening.sql:51`) blocks the nine
privilege columns. But `full_name` is inside the allowed column list, and the
row-level policy still admits the Nazim to **anybody's row**.

So the Nazim changing someone else's name is not a leak or an oversight in the
Dart. It is `profiles_update_nazim` doing exactly what it says, and
`nazim_provider.dart:102-116` using it.

**Its only consumer is `organization_repository.updateProfileDetails`,** which
is the very feature the owner wants removed — so dropping the policy is clean.
`profiles_update_own` (`00_schema.sql:833`, `USING (auth.uid() = id)`) is what
members need and is untouched by that. Every privileged path —
`assign_role()`, `set_profile_active()`, `set_member_rank()` — is
`SECURITY DEFINER` and does not rely on the policy.

## ✅ A37 — WITHDRAWN. Not a bug.

`99f_month_close.sql:67-68` — `close_month(...) RETURNS NUMERIC`. A scalar, so
`_num(balance)` in `month_close_provider.dart:283-285` is correct. I flagged it
as a possible `RETURNS TABLE` without checking.

## ✅ A42 — DOWNGRADED from bug to latent risk.

`audit_log` and `rudad_reports` each have **exactly one** foreign key to
`profiles` today, so the bare `profiles(...)` embeds at
`audit_provider.dart:75` and `nazim_provider.dart:247` resolve correctly right
now. Same for `pocket_to_circle_requests` and `programs`.

It stays on the list because **this is precisely how `expenses` and
`wall_posts` broke** — `99e` added a second FK to one, and `99u` added a
junction table to the other, and each turned a correct query into a total
failure with no warning. The risk is real and prospective, not present.

## ⚠️ A detection note for whoever audits this next

A naive `grep "CREATE POLICY ... ON <table>"` reports **ten finance tables as
RLS-enabled-with-no-policy**, which would be deny-all and catastrophic. They are
not. `99e_finance.sql:528-540` creates their read and write policies inside a
`FOREACH … EXECUTE format('CREATE POLICY "%s_read" ON %I ...')` loop, which no
literal grep can see:

```
aanat_collection · fund_collection · zaati_aanat_collection ·
zakat_transactions · markaz_submissions · opening_balances ·
special_cause_collections · finance_muawineen · finance_members ·
weekly_challenges
```

Recorded so the same false alarm is not raised again. The only reliable check
for this class is `pg_policies` against the live database — which
`test/integration/permissions_test.dart` effectively does per role.

## Structural observations

- **Patch order is load-bearing and not alphabetical.** `00` → `01` → `99` →
  `99a…99z` → `100`…`110`, and **last definition wins**. `99_final_patch.sql`
  alone revokes UPDATE on `profiles` three times (lines 325, 860, plus `99g:208`
  and `01:43`), each followed by a narrower re-grant. Any replay of an earlier
  patch silently undoes a later one — `member_provider.dart:339-342` documents
  exactly this hazard for `avatar_url`.
- **The verification blocks are the best thing in the SQL.** Nearly every patch
  ends in `SELECT … CASE WHEN … THEN 'OK' ELSE 'FAIL'` queries. That habit is
  what makes a schema this layered auditable at all.

---
---

# MASTER REPORT

All eight passes complete. **221 hand-written Dart files (~50,200 lines), 46 SQL
files (12,511 lines), 52 test files, and the build config.** 127 items tracked
in `BUG.md`; 19 of the owner's 44 device items now carry a file and a line
number.

Four findings were **withdrawn or downgraded after checking** rather than left
standing: `A11`, `A26`, `A37` (all false alarms of mine) and `A42` (real but
prospective). A fifth — ten finance tables appearing to be RLS-deny-all — was
caught before it was ever filed. Recording that ratio honestly matters: a
forensic audit that never retracts anything is not being checked.

---

## CROSS-CUTTING PATTERNS

Anti-patterns appearing in 3+ files, with every instance named.

**1. Cache invalidation is hand-maintained, and the lists are incomplete — 7 areas.**
The dominant defect class in this codebase and the direct cause of BUG.md items
1, 6 and 22. A writer invalidates the provider it happens to know about; the
screens read siblings that are never told.
`circles_provider.dart:35-41` · `pockets_provider.dart:73-76, 89-96` ·
`zakat_provider.dart:154, 165, 171` · `collection_provider.dart` (all 8 writes) ·
`month_close_provider.dart:342-348` · `budget_provider.dart:135-144` ·
(members and programmes were fixed this session via `refreshOnChange`).
**The correct pattern is already written down three times** —
`wall_provider.dart:480-488`, `library_provider.dart:277-284`,
`announcements_provider.dart:72-75`. It simply was not applied.

**2. Client-clock timestamps on server records — 13 sites.**
`organization_repository.dart:120` · `zakat_repository.dart:52, 97` ·
`tasks_provider.dart:64` · `prayer_log_provider.dart:38, 92` ·
`collection_provider.dart:425, 447, 486, 521, 542` ·
`expense_admin_provider.dart:513` · `rudad_provider.dart:327` ·
`library_provider.dart:251, 263`.
Two distinct harms: an audit or submission time a wrong device clock falsifies,
and a **local date** deciding which day or month a financial record belongs to.
Plus 8 more in model getters (`A53`) where the device clock decides derived
state — including `profile.dart:59`, a role-handover grace window.

**3. Unchecked `as` casts at the parse boundary — 20 sites.**
`as Map<String, dynamic>` on RPC results: `finance_repository.dart:40, 49, 58,
86, 193` · `zakat_repository.dart:40` (**A10**).
`as int?` where a double can arrive: 12 model sites plus
`member_provider.dart:202, 204` (**A51**, **A32**).
`(json['amount'] as num)` non-null: `expense.dart:121, 187` (**A52**).
The correct defensive shape exists in the same files —
`finance_repository.dart:78`, `budget.dart:82-83`.

**4. Errors matched by searching their message text — 3 sites.**
`collection_provider.dart:25` (`'is closed'`) ·
`month_close_provider.dart:353` (`'still with the Bazm In-Charge'`) ·
`core/supabase_service.dart:48` (`'23505'`). Reword the SQL and the UI silently
degrades to a generic error.

**5. `DateTime.now()` captured in a provider body — 8 sites.**
`search_provider.dart:76` · `finance_attention_provider.dart:61` ·
`nazim_provider.dart:243` · `finance_provider.dart:75, 151, 181, 235`.
Cached with the provider, so each keeps serving last month after midnight on
the 1st.

**6. Bare `profiles(...)` embeds — 4 sites (latent).**
`audit_provider.dart:75` · `promotions_provider.dart:77` ·
`nazim_provider.dart:247` · `expense_admin_provider.dart:439`.
Each has one FK today. `expenses` and `wall_posts` both broke exactly this way.

**7. Author identity passed as a parameter rather than derived — 3 sites.**
`announcements_provider.dart:38` · `tasks_provider.dart:41` ·
`members_provider.addCircleMember`.

**8. Duplicated logic that should be one function — 3 pairs.**
`storage.dart:132-147` vs `:263-279` (URL→key parsing, differing by a constant)
· `csv_export.dart` (`package:csv`) vs `finance_report.dart:164-172`
(hand-rolled) · `app_feedback.dart` vs `AppTextStyles` (a private type scale).

**9. Design tokens that are aliases, not meanings — 6 colour values, 11 off-scale font sizes.**
See `A49`, `A50`.

---

## TOP 10 BUGS BY SEVERITY

| # | File · line | One line | Severity |
|---|---|---|---|
| 1 | `offline_queue_service.dart:84` + `session_service.dart:58` | Queued offline writes replay under **whoever signs in next**, on a device the app explicitly expects to be shared | **CRITICAL** |
| 2 | `offline_queue_service.dart:110-113` | Every `PostgrestException` deletes the queued row — **including an expired JWT (`PGRST301`)**, so a session that lapsed offline drops the whole queue silently | **CRITICAL** |
| 3 | `nudge_provider.dart` vs `99n_nudges.sql` | **The Nazim nudge feature has never worked** — 5 Dart↔SQL mismatches; the Nazim cannot send, nobody can read, and every In-Charge runs the failing query on every dashboard build | **CRITICAL** |
| 4 | `99n_nudges.sql:44-52` | **Any authenticated user may UPDATE any org-wide nudge**, including its message — which renders as coming from the Nazim | **HIGH** |
| 5 | `secure_session_storage.dart:63` | A read outside its try/catch: a corrupt Keystore throws before `runApp` and **the app cannot start**, with no error screen | **HIGH** |
| 6 | `finance_report.dart:71,76` + `finance_provider.dart:48,49,192` | Zakat is inside the grand total in **four Dart places plus the SQL** — items 19/20/21, and the same double-count shape as the Markaz bug | **HIGH** |
| 7 | `expense_admin_provider.dart:539 + 598-609` | Split lines written in a second unguarded statement — a failure leaves an expense claiming `is_split` with no lines, and **the money vanishes from the category breakdown the monthly report is built from** | **HIGH** |
| 8 | `storage.dart:125` | `uploadBookPdf` deletes the old PDF unguarded, so an RLS refusal throws **after** the new upload succeeded — caller sees failure, row keeps the old URL, new object orphaned in a public bucket | **HIGH** |
| 9 | `collection_provider.dart` (8 writes) | Logging a donation refreshes the row and **leaves the balance, carry-forward and collection rate showing the pre-payment figure** | **HIGH** |
| 10 | `finance_report.dart:164-172` | The report CSV writes every number as a quoted string `"61,985"`, so **no spreadsheet can sum it** — which is the file's entire stated purpose | **HIGH** |

---

## TOP 10 PERFORMANCE WINS BY IMPACT-TO-EFFORT

| # | File · change | Effect |
|---|---|---|
| 1 | `finance_report.dart:186-193` — cache the four `pw.Font` objects in a lazy static | Stops re-reading and re-parsing **1–2 MB of TTF on every report build**, on the cheapest Android targeted. Best ratio in the codebase |
| 2 | `offline_queue_service.dart:90-118` — batch replay per table | 40 queued attendance rows go from 40 sequential round trips to 1 |
| 3 | `storage.dart:75` — content hash instead of `?v=<millis>` | The timestamp is written into the **stored** URL, permanently defeating CDN caching for every client, not just the uploader |
| 4 | `prayer_schedule.dart:74-77` — memoize `slotsOf()` | 15 list allocations per second on a dashboard that ticks for the countdown |
| 5 | `search_query.dart:56` — pre-lower the haystack at parse time | 900 string allocations per keystroke on a 300-member roster |
| 6 | `notifications_provider.dart:107` — keep the channel across rebuilds | Currently tears down and recreates the Realtime channel **on every notification**, losing events in the gap |
| 7 | `finance_repository.dart:175-184` — `.count(CountOption.exact)` with `head: true` | Selects rows only to count them; the pattern already exists at `members_provider.circleRosterCount` |
| 8 | `finance_report.dart:146` — drop `Uint8List.fromList(...)` | `doc.save()` already returns `Uint8List`; this copies the whole PDF in memory for nothing |
| 9 | `connectivity_service.dart:15` — re-entrancy guard on `syncPending()` | Connectivity flapping runs overlapping drains that can insert the same row twice |
| 10 | `lib/features/**` — `ListView.builder` for new ledger screens | 70 `ListView(` vs 26 `.builder`; today's are roster-bounded, but the ratio makes unbounded the default for the next one written |

---

## TOP 10 UX IMPROVEMENTS BY EFFORT-TO-IMPACT

| # | Component | Friction now | Fix | Clicks saved |
|---|---|---|---|---|
| 1 | `offline_banner.dart:17` | A false "You're offline" band on **every screen, always** | Wrap in `ClipRect` | 0, but removes a permanent lie |
| 2 | `member_dashboard.dart:529`, `member_more_screen.dart:63` | Honours and Badges **bounce you to the home screen** | `'${Routes.member}/honours'` | ∞ → 1 |
| 3 | All drill-downs (188 `context.go`) | **No back button anywhere** — you must re-navigate from the dashboard | `push()` for drill-downs | 3–4 → 1 per return |
| 4 | Six More screens | No route to your own profile or the library | 2 `MoreTile`s × 6 files | ∞ → 2 |
| 5 | `aanat_tab.dart:185-190` | The Nazim is told to long-press an affordance disabled for them; Finance's hint is at the bottom of a long list | Hide in `readOnly`; move it up | 0 → discoverable |
| 6 | `pocket_ic_provider.dart:212` | A member added today appears on "missed a programme" | Compare `joinedDate` | Removes false follow-ups |
| 7 | `bazm_dashboard.dart:86-120` | Three surfaces for one function on the Bazm dashboard | One card carrying count + total | 3 boxes → 1 |
| 8 | `app_feedback.dart:124-182` | An error's retry button vanishes after 4s | `duration` for actioned errors | Removes a lost action |
| 9 | `money.dart:29` | "level" renders with a green **up** arrow | Third state in the record | Removes a wrong signal |
| 10 | `role_assignment_screen.dart:307` | The pocket picker overflows at 1.3/1.6 text scale | `TextOverflow.ellipsis` | Restores readability |

---

## STRUCTURAL DIAGNOSIS

**The single biggest architectural problem is that this codebase has no single
owner for any table, and therefore no single place where a write is known to
have happened.**

It is visible as three symptoms that are really one. The repository migration
stopped at **5 files out of 36**, so `supabase.` is reached directly from 31
providers while four repositories sit alongside owning nothing — `auth_repository`
does not write `avatar_url` (`member_provider.dart:362` does),
`organization_repository` does not own `org_members` (`members_provider` does).
Because no layer owns a table, **cache invalidation became a per-writer
courtesy**: each write method invalidates whatever its author remembered, which
is why renaming a circle leaves the old name on its detail screen, logging a
donation leaves the balance stale, and closing a month shows a lock beside
unchanged figures. And because the same table is written from several places
with no shared path, **the two halves of a fact drift apart** —
`reassignMemberToPocket` writes `pocket_id` and leaves `circle_id` stale,
routing around patch `108`, which exists solely to keep those two columns in
step.

The fix is not more invalidation lists. It is that a table should have one
module that writes it and one signal that says it changed — which is exactly
what `refreshOnChange` already provides and what this session applied to
members and programmes. Six areas still need it.

The second-order problem is the one the project already names in its own
comments: **SQL and Dart disagree, and nothing can see it.** `flutter analyze`
is clean, 541 offline tests are green, and the nudge feature has still never
worked. The guards written this session (`rpc_shape_test`,
`realtime_publication_test`, `embed_ambiguity_test`) are the right answer;
there simply are not enough of them yet.

---

## PRIORITIZED FIX ORDER

**Week 1 — critical bugs and the one-line wins**
- `A1`/`A2` offline queue: stamp the enqueuing uid and refuse to replay another
  user's rows; treat `PGRST301`/401 as retryable
- `A28`/`A56` nudges: either wire the Dart to the real schema or remove the
  feature and its banner — it currently costs every In-Charge a failing query
  per build. Tighten the UPDATE policy either way
- `A15` `secure_session_storage.dart:63` — move the read inside the try
- Items **11/12** — two path strings
- Item **7** — one `ClipRect`
- Item **43** — delete one card
- Items **4/9** — two tiles × six files
- Item **3** — one `joinedDate` comparison
- `D1`–`D4` — delete the dead file, three dead members and one dead dependency

**Week 2 — money and state architecture**
- Items **19/20/21** Zakat: all four Dart sites **and** the SQL in one change
- `A25` collection writes → finance summary invalidation
- `A27` split lines into one RPC
- `A5` report CSV through `package:csv`
- `A34` the remaining invalidation gaps (circles, pockets, zakat, budget)
- `A10`/`A51`/`A52` the cast layer
- Item **22** month-close refresh

**Week 3 — UX friction and design cohesion**
- Item **14** — `push()` for drill-downs
- Item **24** — hide the hint in `readOnly`, move it up
- Item **41** — collapse three boxes to one
- Item **26** + `A50` — overflow and the type scale
- `A49` — de-alias the colour tokens
- `A6`, `A7`, `A3` — trend arrow, error duration, the `0`-matches-everyone search
- Item **44** — the prayer/Qibla stack, and verify the CSV exports and finance
  PDF that ride the same upgrade

**Week 4 — accessibility, then the unbuilt**
- `A47`/`A48` — the two measured contrast failures
- `A8` — snackbar `liveRegion` (currently **no** success/error is announced)
- `A55` — `Semantics` on the badge and progress widgets
- Items **32/33/42** — the three missing drill-down routes
- Items **2**, **35**, **13** — rank editing, password recovery, book requests

---

## THINGS TO DELETE

- `lib/core/app_exceptions.dart` — **the whole file (33 lines)**.
  `NotAuthenticatedException`, `ClosedMonthException`,
  `UnauthorizedRoleException`: 0 uses each. `OfflineException` used only by the
  next line.
- `lib/core/offline_queue_service.dart:132` `static const offline` — 0 uses, and
  the only thing keeping the file above referenced.
- `lib/core/offline_queue_service.dart:126-129` `clear()` — documented
  "primarily for testing", used by 0 tests and 0 production code.
- `lib/models/profile.dart:115-116` `isRegularMember` — 0 uses, and wrong if it
  were used (a guest satisfies all four negations).
- `pubspec.yaml` `path_provider` — declared, never imported anywhere in `lib` or
  `test`. `hive_flutter` carries its own.
- **Not a deletion but a correction:** `auth_provider.dart:41` documents
  `Profile.toJson()` as "only full_name and phone". It emits `avatar_url` too,
  and has since `99s` §3a. Fix the comment.
