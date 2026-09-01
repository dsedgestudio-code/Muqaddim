# BUILD_17 — The guest account and the universal library

Agreed 2026-08-28. Owner's idea, refined in conversation. Supersedes nothing;
extends `BUILD_12_LIBRARY.md`, which described a library only its In-Charge
could see.

> **The one sentence.** Books stop being something you ask permission for.
> Anyone signed in can search the catalogue and open a PDF; the Library
> In-Charge stops being a gate and becomes the person who decides what the
> library should hold next.

---

## 0. WHY THE LIBRARY DOES NOTHING TODAY

Not a missing feature — one line.

```sql
-- 00_schema.sql:936, the ONLY policy on books
CREATE POLICY "books_access" ON books FOR ALL
  USING (is_library_roofka() OR is_nazim());
```

`books_availability` is `security_invoker = true` and granted to `anon,
authenticated` — so it *looks* public, and returns **zero rows to every
member**, because it inherits the caller's RLS on `books`. The grant is a
promise the policy does not keep.

**Already built, and better than expected:**

| | |
|---|---|
| `books.format` | `'physical' \| 'pdf'` (`99j`) |
| `books.pdf_url` | exists (`99j`) |
| `books_availability` | already refuses to decrement a PDF's copies |
| `library-books` bucket | read policy is `USING (bucket_id = 'library-books')` — **no role test. Files are already world-readable.** |
| Mobile PDFs | already stream from disk, so a 40MB scan will not OOM a cheap Android — **keep it that way** |

So "universal" is roughly one policy plus a screen. The expensive part of this
build is the guest account, not the library.

---

## 1. THE GUEST ACCOUNT

### The fork

Registration ends in three doors, not two:

| Choice | Result |
|---|---|
| Join a circle now | request filed → `/waiting` |
| I'll do this later | `role='member'`, unplaced → `/waiting` |
| I don't want to join a circle | `role='guest'` → `/guest` |

A guest may join a circle later. **It is never a requirement and never
asked for.** A quiet entry on the guest dashboard flips `guest → member` and
files a request — no banner, no reminder, no counter of days waiting. The
moment the app nags a guest, "never a requirement" becomes a lie, and the
tone of this whole app rests on not doing that.

### Why `role` and not a flag

`role` already separates `member` from `roofka`, `dashboardFor` already
switches on it, and every RLS helper (`is_nazim()`, …) reads it. A guest is a
*kind of person*, not a capability toggle.

`99_final_patch.sql:1017` already widened this CHECK once, from
`('nazim','roofka')` to `('nazim','roofka','member')`. Widening it to include
`'guest'` is a move this schema has made before.

### ⚠️ Routing order

`dashboardFor` must test guest **before** the unplaced check. A guest has no
circle by definition, so the existing
`if (circleId == null && pocketId == null) return Routes.waiting` would park
every guest on the waiting screen permanently.

### Waiting vs guest

The waiting screen stays deliberately simple and short-lived — most people are
approved quickly. The guest dashboard is the permanent home, and it is the
waiting screen's bands plus the library. Both get the library; only the guest
account is built to be lived in.

### Privacy — guests are not a roster

Guests do not appear in circle rosters, Nazim member lists, Roufka lists,
leaderboards, engagement, Rudad counts, or search.

**The Library In-Charge sees a guest through the request they filed — never
through a list of guests.** This was argued and settled: downloads are
own-rows-only and search logging carries no user id, so a guest roster gives
the librarian nothing she needs, while creating — inside an Islamic
organisation — a browsable list of people who signed up and declined to join a
circle. Identity scoped to the interaction, not a directory.

⚠️ **Audit item:** most exclusions fall out of having no `circle_id`, but
`allProfiles` does not. A guest appearing in a circle's numbers is a quiet
correctness bug. Check every count before shipping.

---

## 2. THE UNIVERSAL LIBRARY

### Access

```sql
CREATE POLICY "books_select_all" ON books FOR SELECT
  USING (auth.uid() IS NOT NULL);
```

⚠️ `books_access` is `FOR ALL`, so opening reads means splitting it into
explicit INSERT / UPDATE / DELETE policies for the In-Charge and Nazim.
`DROP POLICY … CREATE POLICY` replaces the **whole** expression — anything
left out is revoked, not inherited. The patch needs a verification block that
FAILS if a member can write.

Storage needs no change. `anon`'s grant on `books_availability` is revoked:
signed-out browsing is not wanted, and the grant currently promises rows RLS
will never return.

### One search, no fork before it

Rejected: asking "physical or PDF?" before the search. It makes someone answer
a question before they have said what they want.

One search box. Both formats in the results. The difference lives in the
**action on the card** — "Read now" for a PDF, "Request a copy" for a physical
book — plus a filter chip for people who know what they want.

A guest or waiting user **sees** physical books they cannot borrow, worded
honestly ("held at the library — members can borrow it"). Hiding them makes the
library look emptier than it is, and it gives a guest a reason to join.

### Rights — hosted and linked in one catalogue

`rights` ∈ `own | public_domain | licensed | external`, plus `source_url`.

Own, public-domain and licensed material is uploaded and hosted. Third-party
copyrighted material — the ACCA case — is stored as a **link, not a file**:
"Open source" instead of "Read now". This also absorbs the "an API that fetches
PDFs" idea, since those arrive as link entries.

A PDF row must have either `pdf_url` or `source_url`.

### Search that actually finds the book

`pg_trgm` on a raw title is not enough here. The catalogue will hold
*Tafseer / Tafsir / تفسیر* and *Hadees / Hadith*, and a member will type
whichever spelling they learned.

A generated `search_text` column — title + author + tags, unaccented and
transliteration-folded — with the GIN trigram index on **that**. This is the
difference between fuzzy search and search that works.

### Downloads — counted, never attributed

`book_downloads`, primary key `(book_id, user_id)`, so re-reading does not
inflate the number and a count means **people, not taps**.

- **Exactly one SELECT policy: your own rows.** Same discipline as
  `prayer_log`, where `99z §6` fails the patch if a second SELECT policy ever
  appears. Write the same check here.
- The In-Charge reads a `book_download_counts` aggregate that **returns null
  below a threshold rather than a small number.** At this org's size
  "downloaded 1 time" is a name, especially beside "who just started ACCA".
- Gives the reader a **My shelf** — what they took, re-openable, working
  offline. If it is downloaded it opens with no signal.
- Makes `award_library_achievements()` awardable. It already exists and grants
  nothing today.

⚠️ **`book_downloads` is a composite-PK junction between `books` and
`profiles` — structurally identical to `wall_post_responses`.** It will make
any unhinted `books(...)` / `profiles(...)` embed ambiguous the moment it is
created, which is exactly the bug that took every wall down with `PGRST201`.
`test/providers/embed_ambiguity_test.dart` will fail the instant this table
lands and name the file and the hint. Expect it; do not work around it.

### Failed searches are the acquisition list

The best refinement in this document, and the one most likely to be dropped for
looking like analytics.

Download counts only describe books the library **already has**. The searches
that returned **nothing** describe what it is missing — which is the In-Charge's
entire remaining job. *"Nine people searched ACCA F3 this month. You hold
nothing."*

`book_searches` — the normalised query, whether it returned anything, a
timestamp, and **no user id at all.** Not stored-and-hidden: not collected. It
only has to answer "what is the org looking for", and a name adds nothing to
that while creating something to leak.

⚠️ The library launches nearly empty — `assets/content/hadiths.json` is
hadiths, not a book catalogue. The failed-search list is not a reporting
nicety, it is **how the catalogue gets built.**

### Requests

The rule is not *who may ask*, it is *what they may be given*:

- Anyone signed in may request a book — guest, waiting, member.
- A guest or waiting request can only be fulfilled **as a PDF**.
- Physical lending stays members-only. A physical copy has to come back.

Physical borrowing reuses `book_loans` with a `requested` state rather than a
new table — one table for the whole life of a copy.

### Dropped

**Donations.** Owner's call, on delivery risk. Not in this build.

---

## 3. HADITH — PER PERSON, NOT PER ORGANISATION

Already exists and is thinner than it looks.
[`daily_hadith_card.dart:44`](../lib/widgets/daily_hadith_card.dart) picks
`list[dayOfYear % list.length]` — **one hadith, identical for the entire
organisation, categories ignored**, though `hadiths.json` is already tagged
finance / neutral / general.

```
category = categories[(dayOfYear + seed(userId)) % 3]
hadith   = withinCategory[(dayOfYear + seed(userId)) % withinCategory.length]
```

Deterministic, so it holds still all day — shareable, and it does not reshuffle
on every rebuild. Different for each person. Category rotates, so nobody sits in
"finance" for forty days.

**No table, no query, no backend.** A pure function of user id and date, which
is why it ships in Phase 1 for free.

---

## 4. PHASES

Each ships something usable on its own.

| | | |
|---|---|---|
| **1** | **Universal read** | policy split · guest role · routing · onboarding fork · one library screen shared by guest/waiting/member · per-person hadith |
| **2** | **Find and keep** | `search_text` + trigram · `rights`/`source_url` · `book_downloads` · My shelf · suppressed counts |
| **3** | **The loop** | `book_searches` → acquisition list · requests · physical borrowing via `requested` |

Phase 1 alone turns the library from invisible to usable.

---

## 5. STILL OPEN FROM EARLIER WORK

Not part of this build. Recorded here so it is not lost.

- **The integration suite.** Blocked only on three accounts: **Nazim**, a
  **stacked roofka** (all three IC flags + `department='finance'`), and a
  **plain member in a different circle** — the negative control. `.env.local`
  is gitignored and ready. This is still the largest gap in the project.
- **The audit, half done.** Restricted-privilege writes and ambiguous embeds
  are swept and clean (two bugs found, both fixed). Still to do statically:
  column-name drift, writes to trigger-owned columns, buttons offered to roles
  the policy refuses, unbounded ledger reads in the remaining departments.
  Runtime categories need the accounts.
- **Departments.** Nazim and Circle done, Finance swept. Pocket, Bazm, Library,
  Member remain.
- **Unverified on device**, from this session: the RSVP insert/update fix, the
  Bazm wall `PGRST201` fix, the programmes drill-down, the circle pocket query,
  the two Finance parallel chains.
