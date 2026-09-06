# bugv2.md — second forensic pass

Run 2026-09-05 by four parallel scanning agents over `lib/` (60k lines) and
`supabase/` (19.4k lines), plus a repo-hygiene pass. The first pass is
`AUDIT.md` (2026-08-29) and its tracker is `BUG.md`; this is the second pass
over a codebase that has since grown from 221 files to 248.

## ⚠️ How to read this

**Severity decides what gets fixed unattended.** The rule agreed for this
pass: CRITICAL and HIGH are fixed automatically, with `flutter analyze` and
the full suite green after each fix. MEDIUM and LOW are written up for the
owner to decide. Nothing in the HYG section is acted on at all — those are
proposals about deleting and moving files, and deletion is the owner's call.

**Findings are falsifiable by construction.** Each names a file and line, the
role and path that reaches it, and what concretely goes wrong. A finding you
cannot reproduce from its own text is a bug in the finding.

**Confidence is stated separately from severity.** A HIGH with MEDIUM
confidence is a serious problem the scanner could not fully prove. Read it
before acting on it.

## Tally

| Severity | Count |
|---|---|
| CRITICAL | 1 |
| HIGH | 11 |
| MEDIUM | 23 |
| LOW | 9 |
| **Total** | **44** |

Plus 13 repo-hygiene proposals (4 move-to-vault, 4 delete, 4 keep, 1 wire-up).

## The 12 that get fixed unattended

```
CRITICAL | SQL-01 · The library storage bucket is `Library-books`; every policy, patch and client constant says `library-books`
HIGH     | SQL-02 · 116's "storage buckets are empty" guard cannot see the library bucket, so it green-lights the exact wipe it exists to block
HIGH     | SQL-03 · Patch 125 silently reverted patch 124: the snapshot builder no longer confers the Circle Champion title
HIGH     | SQL-04 · The member leaderboard is permanently empty for the Nazim, and it is the tab that opens by default
HIGH     | SQL-05 · Nineteen tables created after 99's sweeping REVOKE carry the default full ACL, including TRUNCATE
HIGH     | SQL-06 · Any unauthenticated holder of the public anon key can read every org-wide Nazim nudge
HIGH     | CORE-01 · Every budget extension request reads "Bazm (all pockets)"
HIGH     | CORE-02 · The RSVP tally query orders on a UUID and calls it newest-first
HIGH     | FEAT-B-01 · A Bazm In-Charge's search results silently bounce them home instead of opening attendance
HIGH     | FEAT-B-02 · "Add Member" from the Pocket roster pushes nothing — it replaces the stack, stranding the In-Charge on the new screen
HIGH     | FEAT-B-03 · The Nazim's own dashboard tab-switcher pushes instead of replacing — and evades the very guard test written to catch this
HIGH     | FEAT-A-01 · Editing a fractional-rupee entry silently rounds it away
```

## Status key

`[ ]` open · `[~]` in progress · `[x]` fixed, tests green · `[D]` verified by
the owner · `[?]` needs a decision

⚠️ **`[x]` is not done.** Same rule `BUG.md` sets: only the owner moves
something to `[D]`.

---

# SQL — 66 patches, 19.4k lines


Scanned: all 66 files in `supabase/` (19,361 lines) — 18 read in full or in
substantial part (125, 126, 127, 128, 124, 117, 119, 122, 99h, 99i, 116, 99a §4,
99e §8, 99_final §8, 00_schema §6/§9, plus the three untracked scripts), the
remainder swept by grep for the specific defect classes below. Every catalogue
claim in this document was **verified against the live database read-only**
(`SELECT` only, no writes), including RLS policy text, table and column ACLs,
function volatility/definer/`search_path`, storage policies and bucket ids,
the realtime publication, `pg_cron` jobs and their run history — so coverage of
the *defect classes* is complete across all 66 files even where the file itself
was only skimmed. Client-facing read RPCs were additionally executed live as a
real Nazim, a real Circle In-Charge and a real plain member. Not opened in full:
see Coverage.

## Findings

### SQL-01 · The library storage bucket is `Library-books`; every policy, patch and client constant says `library-books`
- **Severity:** CRITICAL
- **Category:** CORRECTNESS
- **Where:** `supabase/99i_library.sql:106-118` (the four policies), `lib/core/storage.dart:36`, `supabase/empty_storage_buckets.mjs:43`
- **What goes wrong:** The bucket that actually exists is named `Library-books`
  (capital L, created 2026-08-24, before 99i). Postgres and the storage API
  compare `bucket_id` case-sensitively. So a Library Roufka — or the Nazim, who
  the same policy admits — adding a book with a cover or a PDF calls
  `supabase.storage.from('library-books').uploadBinary(...)`, which resolves to
  a bucket that does not exist and throws `Bucket not found` (404). Cover upload,
  PDF upload, PDF replace and PDF delete are all dead. `getPublicUrl` likewise
  builds URLs against a nonexistent bucket, so any cover that somehow landed
  would 404 for every reader. Live state is consistent with this: `books` = 0
  rows, `storage.objects` in that bucket = 0.
- **Evidence:** live `storage.buckets` → `Library-books | rudad-reports | avatars | wall-images | finance-reports`; live `storage.objects` policy `library_books_write` → `WITH CHECK ((bucket_id = 'library-books'::text) AND (is_library_roofka() OR is_nazim()))`; `lib/core/storage.dart:36` → `static const libraryBooks = 'library-books';`
- **Fix:** Rename the bucket to `library-books` in the Supabase dashboard
  (Storage → bucket → rename), which fixes all four policies, both Dart upload
  paths and 116 at once. Renaming the bucket is strictly safer than editing the
  four policies plus the Dart constant plus 116 plus the `.mjs`, and the bucket
  holds zero objects so nothing is at risk. Then re-run 99i §4's first check and
  confirm it prints `OK — matches the policies` instead of `MISMATCH`.
- **Confidence:** HIGH — bucket id, all four policy predicates and the Dart
  constant read directly; bucket creation date (2026-08-24) predates 99i
  (2026-08-26), so 99i's own check printed `MISMATCH` on its first run.

### SQL-02 · 116's "storage buckets are empty" guard cannot see the library bucket, so it green-lights the exact wipe it exists to block
- **Severity:** HIGH
- **Category:** LIES
- **Where:** `supabase/116_wipe_the_dummy_data.sql:332`, and again at `:414`; `supabase/empty_storage_buckets.mjs:43`
- **What goes wrong:** §4 refuses to continue while any object remains, because
  §5's account deletion "can fail on `storage.objects.owner`". It counts
  `storage.objects WHERE bucket_id IN ('avatars','library-books','rudad-reports','wall-images')`.
  `library-books` does not exist (SQL-01), so library objects are invisible to
  the guard: it reports zero, prints `Storage buckets are empty. Continuing.`
  and lets the wipe proceed with the library bucket full — which is precisely
  the foreign-key failure the guard was written to prevent. §6's verification
  count at `:414` has the same blind spot, so the post-run report also claims
  clean. `empty_storage_buckets.mjs` iterates the same wrong name, so the
  operator's automated remedy skips the bucket too.
- **Evidence:** `116:332` → `WHERE bucket_id IN ('avatars', 'library-books', 'rudad-reports', 'wall-images');` — and the message it raises names the same four: `'library-books, rudad-reports and wall-images from the dashboard'`
- **Fix:** Subsumed by SQL-01's bucket rename. If the bucket is not renamed,
  change all three sites to `'Library-books'`. Better: make the guard
  bucket-name-agnostic — `SELECT COUNT(*) FROM storage.objects` with no
  `bucket_id` filter — so it cannot be defeated by a name drifting again.
- **Confidence:** HIGH.

### SQL-03 · Patch 125 silently reverted patch 124: the snapshot builder no longer confers the Circle Champion title
- **Severity:** HIGH
- **Category:** DEAD
- **Where:** `supabase/125_why_this_circle_was_crowned.sql:84-160` (the replacement body)
- **What goes wrong:** 124 §4 added three lines to `leaderboard_build_snapshot()`:
  a `v_prev_year` declaration, a `SELECT year INTO v_prev_year`, and the
  year-boundary `PERFORM confer_circle_champion_title(v_prev_year)`. 125 §2
  replaced the whole function and its own header says it worked *"FROM THE
  DEPLOYED BODY OF 123"* — naming the wrong predecessor — so all three lines are
  gone. `confer_circle_champion_title(INT)` is `REVOKE`d from PUBLIC, anon **and**
  authenticated (124:170), and the builder was its only caller, so there is now
  no path by which the title can ever be conferred. Confirmed against the live
  function: it contains `programs_held` (125 applied) but neither
  `confer_circle_champion_title` nor `v_prev_year`. The 'Circle Champion' row
  exists in `ceremonial_titles` with 0 assignments. 124's §5 check for exactly
  this (`LIKE '%confer_circle_champion_title(v_prev_year)%'`) passed when 124 ran
  and was never re-run; 125's checks verify the TimeZone pin and the
  `award_circle_leaderboard_achievements` call survived, but not this one.
  This is the file's own stated hazard — *"this project has already shipped one
  CREATE OR REPLACE that silently dropped a guard the author had not noticed was
  there"* — happening in the same paragraph that warns about it.
- **Evidence:** live `SELECT pg_get_functiondef(...) LIKE '%confer_circle_champion_title%'` → `false`; `... LIKE '%programs_held%'` → `true`. A line-diff of 124's builder body against 125's shows the *only* removals are `v_prev_year INT;`, `SELECT year INTO v_prev_year FROM leaderboard_seasons WHERE id = v_prev;` and the `IF v_prev_year IS NOT NULL AND v_prev_year < v_year THEN PERFORM confer_circle_champion_title(v_prev_year); END IF;` block.
- **Fix:** One patch re-applying 125's deployed body with 124's three lines put
  back in their original positions (`v_prev_year` in DECLARE; the `SELECT year
  INTO` immediately after the `v_prev` resolution; the `IF` block immediately
  after the ON-CONFLICT race is resolved and before the circle standings
  INSERT). Add 124's `LIKE '%confer_circle_champion_title(v_prev_year)%'` check
  to the new file so a future replace cannot drop it silently again.
- **Confidence:** HIGH — verified against the live catalogue, not just the files.

### SQL-04 · The member leaderboard is permanently empty for the Nazim, and it is the tab that opens by default
- **Severity:** HIGH
- **Category:** CORRECTNESS
- **Where:** `supabase/118_leaderboard_engine.sql:930-963` (`leaderboard_members()`), consumed at `lib/features/shared/leaderboard_screen.dart:101`
- **What goes wrong:** `leaderboard_members()` filters
  `WHERE p.circle_id = (SELECT circle_id FROM me) AND p.circle_id IS NOT NULL`.
  The Nazim has `circle_id = NULL` by design — 117 explicitly nulls it on
  promotion, because *"a Nazim holds the whole Jamiyat, not a circle inside it"*.
  So the subquery yields NULL, both predicates fail, and the board returns zero
  rows. `leaderboard_screen.dart:101` sets `_board = LeaderboardBoard.members` as
  the initial state, so the Nazim taps Leaderboard (their tab index 2) and lands
  on an empty Members board with an empty-state illustration and no explanation.
  Verified live: the same call returns 5 rows for a Circle In-Charge and 5 for a
  plain member, and **0 for the Nazim**. Also affects the two live profiles with
  no circle (`azazel`, `New User`) and every Guest.
- **Evidence:** live `SELECT count(*) FROM leaderboard_members()` under
  `request.jwt.claims.sub` = the Nazim → `0`; under a Circle In-Charge → `5`.
  Function body: `WHERE p.circle_id = (SELECT circle_id FROM me) AND p.circle_id IS NOT NULL AND p.is_active`
- **Fix:** Decide what the member board means for someone with no circle. The
  smallest correct change is in SQL: when `my_circle_id()` is NULL **and**
  `is_nazim()`, drop the circle predicate and rank every active member org-wide
  (the Nazim already has `profiles_select_nazim` over all rows, so nothing is
  leaked). For a non-Nazim with no circle, returning empty is the honest answer —
  but the client should then say "join a circle to see this board" rather than
  render the generic empty state. Do not fix this by defaulting the tab to
  Circles: that hides it for the Nazim and leaves it broken for Guests.
- **Confidence:** HIGH — reproduced live for all three roles.

### SQL-05 · Nineteen tables created after 99's sweeping REVOKE carry the default full ACL, including TRUNCATE
- **Severity:** HIGH
- **Category:** SECURITY
- **Where:** `supabase/99_final_patch.sql:850-855`; the tables created in `99e_finance.sql:42-286`, `99g_rudad.sql:219`, `99n_nudges.sql:7`, `99o_org_settings.sql:7`, `99u_wall_announcements.sql:52`, `99z_prayer_log.sql:48`, `112_a_reader_may_ask.sql:37`
- **What goes wrong:** `99_final_patch.sql:850` runs `REVOKE ALL ON ALL TABLES IN
  SCHEMA public FROM anon` and `:855` runs `REVOKE TRUNCATE, REFERENCES, TRIGGER
  ON ALL TABLES IN SCHEMA public FROM anon, authenticated`. Both are
  point-in-time: they apply to the tables that exist when 99 runs. Supabase's
  default privileges then hand the full ACL to `anon` and `authenticated` on
  every table created afterwards, and no later patch re-runs the sweep. Verified
  live: `authenticated` holds `TRUNCATE` on 19 base tables — the entire finance
  ledger (`aanat_collection`, `fund_collection`, `zaati_aanat_collection`,
  `zakat_transactions`, `markaz_submissions`, `opening_balances`, `month_closes`,
  `expense_splits`, `expense_categories`, `finance_members`, `finance_muawineen`,
  `special_causes`, `special_cause_collections`) plus `prayer_log`,
  `wall_post_responses`, `in_app_notifications`, `book_requests`, `org_settings`
  and `nazim_nudges`. **TRUNCATE is not filtered by RLS.** `anon` additionally
  holds stray SELECT/INSERT/UPDATE/DELETE on six of those tables. 118 §2 and 127
  §2 both close this correctly for their own tables with `REVOKE ALL ... GRANT
  back`, which is the pattern the rest never got.
- **Evidence:** live — `has_table_privilege('authenticated', c.oid, 'TRUNCATE')` true for 19 `relkind='r'` tables in `public`. `99_final_patch.sql:855` → `REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public FROM anon, authenticated;`
- **Fix:** One patch that re-runs the sweep and then makes it durable:
  `REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public FROM anon,
  authenticated;` plus `REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
  GRANT SELECT ON circles TO anon;` (99's intent), and then
  `ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE TRUNCATE, REFERENCES, TRIGGER
  ON TABLES FROM anon, authenticated;` so tables added by future patches inherit
  the closed default instead of needing to remember.
- **Confidence:** HIGH for the grants (read live). **MEDIUM for direct
  exploitability, and deliberately rated HIGH not CRITICAL because of it:**
  PostgREST exposes no TRUNCATE verb, so reaching this over HTTP with a JWT is
  not currently possible — it is a standing defence-in-depth hole that becomes
  live the moment anything gains SQL execution, not a hole a client can walk
  through today. The `anon` DML grants in the same list *are* HTTP-reachable but
  are held shut by RLS everywhere except SQL-06.

### SQL-06 · Any unauthenticated holder of the public anon key can read every org-wide Nazim nudge
- **Severity:** HIGH
- **Category:** SECURITY
- **Where:** `supabase/99n_nudges.sql:19-30` (`nazim_nudges_select`), grants from the same file
- **What goes wrong:** The SELECT policy is
  `is_nazim() OR (target_scope = 'all') OR ((target_scope='circle_incharges') AND is_circle_incharge()) OR ...`.
  The second branch has **no `auth.uid() IS NOT NULL` guard**, so it is true for
  the `anon` role, whose `auth.uid()` is NULL. `anon` also still holds a SELECT
  grant on `nazim_nudges` (SQL-05's root cause — the table was created after 99's
  `REVOKE ALL ... FROM anon`). The anon key ships inside the published app and is
  public by design. So anyone who extracts it can `GET /rest/v1/nazim_nudges` with
  no account and read the `message`, `sender_id`, `created_at` and `read_by` of
  every nudge the Nazim broadcast to the whole organisation. Contrast
  `org_settings_select` and `circles_select_all` on the same database, which both
  correctly lead with `auth.uid() IS NOT NULL`.
- **Evidence:** live `pg_policies` → `nazim_nudges_select | SELECT | (is_nazim() OR (target_scope = 'all'::text) OR ...)`; live `role_table_grants` → `nazim_nudges | anon | SELECT` (also INSERT, DELETE — both held shut, INSERT by `is_nazim()` in the check and DELETE by there being no DELETE policy at all).
- **Fix:** Recreate the policy with the guard the sibling branches imply:
  `USING (auth.uid() IS NOT NULL AND (is_nazim() OR target_scope = 'all' OR ...))`,
  and `REVOKE ALL ON nazim_nudges FROM anon;`. Apply the same
  `auth.uid() IS NOT NULL` lead to `nazim_nudges_update`, which carries the
  identical predicate.
- **Confidence:** HIGH for the hole. The table currently holds **0 rows**, so
  nothing has leaked yet — it goes live the first time a Nazim posts an org-wide
  nudge, which is the feature's main use. Rated HIGH rather than CRITICAL for
  that reason, and because the content is a broadcast message rather than
  personal or financial data.

### SQL-07 · `unregister_device()` is SECURITY DEFINER and checks nothing at all
- **Severity:** MEDIUM
- **Category:** SECURITY
- **Where:** `supabase/127_a_notification_that_reaches_a_closed_phone.sql:150-155`
- **What goes wrong:** `unregister_device(p_token TEXT)` is `SECURITY DEFINER`,
  granted to `authenticated`, and its entire body is
  `DELETE FROM user_devices WHERE fcm_token = p_token;` — no `auth.uid()` check,
  no ownership check, no role check. Any signed-in user who obtains another
  person's FCM token can silence that person's push notifications permanently.
  This is the same shape as the three holes 117, 119 and 126 closed, one step
  further along: it checks neither scope *nor* role. The comment rationalises it
  — *"the row may by then belong to nobody the client can prove it owns"* — which
  is true of the sign-out race it was written for but does not require dropping
  the check entirely.
- **Evidence:** `127:151-155` →
  `CREATE FUNCTION unregister_device(p_token TEXT) RETURNS VOID AS $$ DELETE FROM user_devices WHERE fcm_token = p_token; $$ LANGUAGE sql VOLATILE SECURITY DEFINER`
- **Fix:** `DELETE FROM user_devices WHERE fcm_token = p_token AND (user_id = auth.uid() OR user_id IS NULL);`
  — that still covers the stated sign-out case (a row whose owner has moved on)
  while refusing to delete a device that demonstrably belongs to somebody else.
  If the handover case genuinely needs the unconditional delete, gate it on
  `auth.uid() IS NOT NULL` at minimum.
- **Confidence:** HIGH that the check is absent. MEDIUM on impact, and rated
  MEDIUM not HIGH because exploiting it needs a ~160-character FCM token that is
  never exposed through any API in this schema (`user_devices` SELECT is
  `user_id = auth.uid()` and `anon` holds nothing on the table).

### SQL-08 · `nazim_summary()` is ungated, SECURITY INVOKER, and returns different numbers to every caller without saying so
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `supabase/102_dashboard_summaries.sql` (`nazim_summary()`, `LANGUAGE sql STABLE`, no `SECURITY DEFINER`)
- **What goes wrong:** The function has no `is_nazim()` gate and holds EXECUTE
  for both `anon` and `authenticated`. Being SECURITY INVOKER, its counts are
  narrowed by the caller's own RLS. Verified live, the identical call returns
  `member_count = 15` to the Nazim, `5` to a Circle In-Charge and `0` to a plain
  member, while `circle_count`, `pocket_count`, `expected_rudad` and
  `finance_balance` stay org-wide for everyone. This is the project's named
  failure mode #3: the function is only correct because a policy happens to
  narrow it, and it degrades into a plausible-looking wrong answer rather than a
  refusal when the caller changes. Any future screen or debug path that calls it
  off the Nazim dashboard will silently show a partial organisation.
- **Evidence:** live, same statement under three JWTs —
  `naz=true → member_count 15` · `naz=false (circle IC) → member_count 5` ·
  `naz=false (member) → member_count 0`.
- **Fix:** Add `IF NOT is_nazim() THEN RAISE EXCEPTION ... USING ERRCODE='42501'; END IF;`
  (which makes it plpgsql) or make it `SECURITY DEFINER` with an `is_nazim()`
  guard so it either returns the true org-wide figures or refuses — never a
  narrowed subset. Either way `REVOKE EXECUTE ... FROM PUBLIC, anon`.
- **Confidence:** HIGH on the behaviour. MEDIUM on impact: today only the Nazim
  dashboard calls it, so no user currently sees a wrong number.

### SQL-09 · `leaderboard_bazm_trend()` is built, granted and documented, and nothing calls it
- **Severity:** MEDIUM
- **Category:** REDUNDANT
- **Where:** `supabase/124_a_champion_and_a_trend.sql:418-484`
- **What goes wrong:** 124 §5 builds a seven-column period-over-period trend for
  the Bazm In-Charge (programmes logged, active pockets, pockets turned out,
  current vs previous period, with the year-end index-36 wraparound handled),
  `REVOKE`s it from PUBLIC and anon and `GRANT`s it to `authenticated`. There is
  no Riverpod provider, no model and no screen: a grep of `lib/` for
  `bazm_trend` / `bazmTrend` returns nothing, and the only `Trend` matches are
  the unrelated finance `trend()` helper and `Icons.trending_up`. Roughly 70
  lines of carefully-reasoned SQL with a designed spec reference (D-6) and no
  consumer. Unlike SQL-03 this is not a regression — it was never wired.
- **Evidence:** `124:484` → `GRANT EXECUTE ON FUNCTION leaderboard_bazm_trend() TO authenticated;`; `grep -rni "bazm_trend\|bazmTrend" lib/` → no matches.
- **Fix:** Worth wiring, not deleting. It needs one `@riverpod` future provider
  calling `supabase.rpc('leaderboard_bazm_trend')`, a small model for the seven
  columns, and a card on the Bazm In-Charge dashboard. The RPC already returns
  no rows for anyone who is not the Bazm In-Charge (it self-gates on
  `is_bazm_incharge()`), so the widget needs no role check of its own — render
  nothing on an empty list.
- **Confidence:** HIGH.

### SQL-10 · `weekly_challenges` has been deny-all since 00_schema and nothing anywhere uses it
- **Severity:** MEDIUM
- **Category:** DEAD
- **Where:** `supabase/00_schema.sql:563` (table), `:819` (`ENABLE ROW LEVEL SECURITY`), `:1072-1074` (the policies, commented out)
- **What goes wrong:** The table is created, RLS is enabled, and the two policies
  that would make it readable sit commented out at `00_schema.sql:1073-1074`.
  RLS on with zero policies is deny-all, so the table has been unreadable and
  unwritable by every client role since the schema was first applied. Nothing in
  `lib/` references it — no model, no provider, no screen, no column name. Live
  confirmation: it is one of exactly two `relrowsecurity` tables in `public` with
  no policy (the other, `app_settings`, is deliberately deny-all per 127). Five
  later patches mention it only as a cautionary example. `99_final_patch.sql:836`
  even grants `authenticated` full DML on it, which RLS then refuses.
- **Evidence:** `00_schema.sql:819` → `ALTER TABLE weekly_challenges ENABLE ROW LEVEL SECURITY; -- added, see note`; `:1073` → `-- CREATE POLICY "wc_select_all" ON weekly_challenges FOR SELECT USING (auth.uid() IS NOT NULL);`
- **Fix:** Drop the table. There is no feature behind it, no client code, and no
  data (0 rows). If weekly challenges are still wanted for a later build, they
  will need a different shape anyway — the current columns carry no
  circle/pocket scope, so they could never have been scoped. Deleting it also
  removes the whitelist exception in SQL-11.
- **Confidence:** HIGH.

### SQL-11 · The RLS-coverage check hardcodes its one known failure, so it now mislabels a deliberate one
- **Severity:** LOW
- **Category:** LIES
- **Where:** `supabase/99a_build08_gaps.sql:210-216`, and the same exclusion at `supabase/99e_finance.sql:706`
- **What goes wrong:** 99a §4's check lists every RLS-on-no-policy table and
  labels it `CASE WHEN c.relname = 'weekly_challenges' THEN 'OK — deferred to
  BUILD_16' ELSE 'FAIL' END`. That whitelist is now stale in both directions:
  re-running 99a today prints `app_settings | FAIL` even though 127 §4 made
  `app_settings` deny-all **on purpose** (it holds a service-role key and is read
  only by definer functions), and 99e:706 hardcodes the same single exclusion.
  A reader replaying the patches sees a FAIL on the one table whose deny-all
  state is correct, and has no way to tell it from a real regression. This is not
  a check that cannot fail — it is a check whose pass/fail labels are now
  inverted for one row.
- **Evidence:** `99a:211-212` → `CASE WHEN c.relname = 'weekly_challenges' THEN 'OK — deferred to BUILD_16' ELSE 'FAIL' END AS status`; live query returns exactly two rows, `app_settings` and `weekly_challenges`.
- **Fix:** Replace the hardcoded name with an intent marker so the exception
  travels with the table rather than with the check — e.g. compare against
  `obj_description(c.oid)` containing `deny-all: intentional`, and put that
  `COMMENT ON TABLE app_settings` in place. Failing that, add `app_settings` to
  both whitelists in the same edit. Dropping `weekly_challenges` (SQL-10) removes
  half the problem.
- **Confidence:** HIGH.

### SQL-12 · `leaderboard_standing_detail()` resolves the newest season, not the season the caller is looking at
- **Severity:** LOW
- **Category:** CORRECTNESS
- **Where:** `supabase/125_why_this_circle_was_crowned.sql:280-283`
- **What goes wrong:** The boards resolve their season with
  `leaderboard_current_season()`, which builds this period's snapshot if it does
  not exist. The detail function instead takes
  `SELECT se.id FROM leaderboard_seasons se ORDER BY se.year DESC, se.period_index DESC LIMIT 1`
  and cannot heal (it is STABLE on purpose, and correctly so). If the detail RPC
  is ever reached before the board's own call in that session — a deep link, a
  restored route, a cached board rendered from a previous run — it explains the
  *previous* period's standing while the card shows the current rank, with no
  error and no visible difference. The function's own comment acknowledges the
  dependency: *"It is only ever called for an entity the caller already saw on a
  board."* That is an ordering assumption held by convention, not by code.
- **Evidence:** `125:282` → `SELECT se.id INTO v_season FROM leaderboard_seasons se ORDER BY se.year DESC, se.period_index DESC LIMIT 1;` versus `126:186` → `v_season := leaderboard_current_season();`
- **Fix:** Have the client pass the `season_id` it already received with the row
  it is explaining, so the breakdown provably matches the rank on screen — one
  extra argument, and the STABLE declaration survives. Alternatively resolve by
  `(year, period_index) = (current year, leaderboard_period_index(CURRENT_DATE))`
  and return no rows when that season does not yet exist, which is at least an
  honest empty rather than a wrong period.
- **Confidence:** MEDIUM — the failure needs the detail call to land before any
  board call, which today's navigation makes unlikely. Reported LOW for that
  reason.

### SQL-13 · Patch 128's proof-of-life check deletes by type, and reports every failure as SKIP
- **Severity:** LOW
- **Category:** LIES
- **Where:** `supabase/128_the_push_that_never_left_the_database.sql:163-171`
- **What goes wrong:** Two small things in the check the file was written to
  introduce. (a) Cleanup is
  `DELETE FROM in_app_notifications WHERE user_id = v_user AND type = 'system_check'`
  — it deletes by type rather than by the id it just inserted, so it also removes
  any pre-existing `system_check` notification for that user, including the one
  127 §6 may have left behind. (b) The whole `DO` block's outer handler turns
  *any* exception into `SKIP §3 could not measure the queue`. The comment
  justifies this for the genuinely flaky case (pg_net's worker draining
  `net.http_request_queue` between the two reads), but the same handler swallows
  a missing `net` schema, a revoked read on the queue, or a hard failure of the
  INSERT — all of which would be real breakage reported as a skip. It is a
  smaller version of the 127 §6 problem this file exists to document.
- **Evidence:** `128:163-164` → `DELETE FROM in_app_notifications WHERE user_id = v_user AND type = 'system_check';`; `128:165-170` → `EXCEPTION WHEN OTHERS THEN ... RAISE NOTICE 'SKIP §3 could not measure the queue: % (%)'`
- **Fix:** Capture the inserted id with `RETURNING id INTO v_id` and delete on
  that id alone. Narrow the outer handler to the one case it argues for — catch
  nothing, and instead compare `v_after >= v_before` with an explicit
  `IF v_after = v_before THEN 'FAIL'` so a drained queue reads as inconclusive
  while a genuine error still aborts loudly.
- **Confidence:** HIGH on both points. LOW severity: push is currently
  configured and working (verified live — pg_net installed in schema `net`, both
  `app_settings` rows present, `trg_push_notification` attached to
  `in_app_notifications`), so the check is passing for the right reason today.

## Coverage

**Read in full or substantially:** `128` (all 171 lines), `127` (all 372),
`126` (all 434), `125` (all 473), `124` §1–§4 and §5's function body,
`117` §1–§2, `119` header, `122` header, `99h` §1–§2, `99i` §3–§4,
`116` header + §2 + §4 + §6, `99a` §4, `99e` §8 verification block,
`99_final_patch` §8 (grants) , `00_schema` PART 6 (RLS) + PART 9 (the commented
policies) + the `org_members`/`weekly_challenges` definitions, `118`'s
revoke/grant pairing throughout, `102`'s three summary functions (live source).
Cross-checked against `BUG.md` (no finding here duplicates an item marked `[x]`
or `[D]`) and against `lib/core/storage.dart`,
`lib/features/shared/leaderboard_screen.dart`, `lib/models/leaderboard_standing.dart`,
`lib/providers/leaderboard_provider.dart` and `lib/providers/members_provider.dart`
for the client half of SQL-01, SQL-04 and SQL-09.

**Swept by grep + live catalogue, not read line by line:** `00a`, `00b`, `00c`,
`00d`, `01_hardening`, `02_adversarial_tests` (654 lines), `99_final_patch`
outside §8 (1310 lines), `99b`, `99d`, `99e` outside §8 (757), `99f`, `99g`,
`99j`, `99k`, `99l`, `99m`, `99n`, `99o`, `99p`, `99q` (750), `99r`, `99s`,
`99t`, `99u`, `99v`, `99w`, `99x`, `99y`, `99z`, `100`–`115`, `118` outside the
grant blocks (1108), `120`, `121` (815), `123`, `diagnose_wall.sql`,
`seed_library_demo.sql`, `verify_cron.sql`, `promote_to_nazim.sql`.

That sweep was not a text search alone — the following were checked exhaustively
against the **live database**, which covers every one of those files for these
defect classes: RLS-enabled-with-no-policy (2 found, both explained above);
`TRUNCATE`/`REFERENCES`/`TRIGGER` and `anon` DML on every base table and view;
every `SECURITY DEFINER` function's `search_path` (**all present** — no
privilege-escalation vector found); every `STABLE`/`IMMUTABLE` function's body
searched for writes and for transitive calls to the writing
`leaderboard_current_season()`/`leaderboard_build_snapshot()` (**none** — no
25006 risk); every definer function taking arguments that tests an In-Charge
role, checked for a matching scope test (`assign_role` and `set_member_rank`
matched the grep but are both gated on `is_nazim()` — false positives,
not reported); the full text of all 90-odd `pg_policies` rows in `public` and all
18 in `storage`; view `security_invoker` flags (all 18 set — the `anon` SELECT
grants on views are therefore inert, folded into SQL-05 rather than reported
separately); the realtime publication against every `table:` literal in `lib/`
(**clean** — every subscribed table is published); and `pg_cron` jobs plus their
run history (**all three healthy**, `remind_missing_rudad` verified to have
produced four correct notifications this morning).

**Not covered:** I did not attempt any write, so guard triggers, `RAISE
EXCEPTION` paths, `WITH CHECK` clauses and the definer setters were verified by
reading and by their *negative* case only (`set_circle_avatar` refuses a
non-In-Charge — confirmed by 126's own DO block). Whether a legitimate In-Charge
can successfully write through them is unproven here. The finance month-close
and budget-extension state machines (`99f`, `99q`, ~980 lines together) were
swept for the defect classes above but their business logic was not traced;
likewise `121`'s fifteen achievement award functions, which were checked for
grants and volatility but not for whether each badge's criteria are reachable.
`02_adversarial_tests.sql` was not run.


---

# CORE — providers, widgets, core, app, models (24.7k lines)


Scanned: all 36 files in `lib/providers/`, all 20 in `lib/core/` (including the
4 repositories), `lib/app/app.dart` and `lib/app/router.dart` in full, all 16
`lib/models/`, and `lib/widgets/` by targeted read (the 9 state-bearing widgets
in full) plus a mechanical sweep of the other 36 for controllers, timers,
listeners and disposal. `lib/app/theme.dart` (1,395 lines) was read structurally
rather than line by line — every contrast ratio it asserts was recomputed
instead. `flutter analyze` is clean (verified, 157s). `*.g.dart` skipped as
instructed.

Cross-checked against `BUG.md`: two items it counts as resolved are still live
in the code (CORE-02 and CORE-14) and one "fix" landed on a provider nothing
watches (CORE-05). Those are called out explicitly.

## Findings

### CORE-01 · Every budget extension request reads "Bazm (all pockets)"
- **Severity:** HIGH
- **Category:** CORRECTNESS
- **Where:** `lib/providers/budget_provider.dart:66-75`, with `lib/models/budget.dart:155-158`
- **What goes wrong:** The Nazim opens `/nazim/budgets`. Every pending
  extension request — a circle's, a pocket's, the Bazm's — is labelled
  **"Bazm (all pockets)"**, because the query never asks for a scope name and
  the model's last fallback is that literal. The Nazim is approving a rise in a
  spending ceiling without being told whose ceiling it is. `budgets_screen.dart`
  renders it twice: on the decision card (`:282`) and inside the confirmation
  sentence (`:389` — "X's ceiling for 9/2026 becomes …").
- **Evidence:** the query selects no name at all —
  ```dart
  .from('budget_extension_requests')
  .select('*, profiles!budget_extension_requests_requested_by_fkey(full_name)')
  ```
  and `budget_extension_requests` has **no `scope_name` column**
  (`supabase/99q_budgets.sql:70-94`); `scope_name` exists only on the
  `budget_status` VIEW (`99q_budgets.sql:371`). So the model falls all the way
  through:
  ```dart
  scopeName: json['scope_name'] as String? ??
      (json['circles']?['name'] as String?) ??
      (json['pockets']?['name'] as String?) ??
      'Bazm (all pockets)',
  ```
  Neither `circles(name)` nor `pockets(name)` is selected either.
- **Fix:** add the two embeds to the select —
  `'*, profiles!budget_extension_requests_requested_by_fkey(full_name), circles(name), pockets(name)'`.
  Both are real FKs on `scope_id`? They are **not** — `scope_id` is a bare UUID
  with no FK, so PostgREST cannot embed it. The correct fix is therefore a
  `budget_extension_status` view alongside `budget_status`, joining
  `circles`/`pockets` the same way (`99q_budgets.sql:371-379` is the template),
  and pointing this query at it.
- **Confidence:** HIGH — the column does not exist and the embeds are not
  requested; the fallback is the only branch that can be reached.

### CORE-02 · The RSVP tally query orders on a UUID and calls it newest-first
- **Severity:** HIGH
- **Category:** CORRECTNESS · also LIES
- **Where:** `lib/providers/wall_provider.dart:334-343`
- **What goes wrong:** `wall_rsvp_counts` is grouped by `post_id` and has **no
  timestamp column** (`supabase/99x_wall_replies.sql:67-77`). Ordering by
  `post_id DESC` is ordering by a random UUID, so `.limit(50)` still returns an
  arbitrary 50 rows — exactly the defect `BUG.md` records as fixed
  (`[x] A30 … Now ordered`). Worse, this provider is **not scoped to a wall**,
  and `wall_rsvp_counts` is `security_invoker`: for a **Circle In-Charge** RLS
  narrows it to their own circle and 50 is plenty; for a **Nazim**,
  `wall_select_circle` leads with `is_nazim()`, so the view returns answered
  posts from *every wall in the organisation* and the 50 that come back are a
  uuid-ordered slice across all of them. A Nazim opening `/nazim/circle-walls →
  a circle` sees posts with no tally under them and no error anywhere.
- **Evidence:**
  ```dart
  // Newest-first matches the page of posts the wall itself loads.
  supabase.from('wall_rsvp_counts').select('*')
      .order('post_id', ascending: false)
      .limit(kPageSize),
  ```
- **Fix:** make it a family keyed on the post ids actually on screen —
  `.inFilter('post_id', visiblePostIds)` with no limit — so the tallies always
  belong to the posts being rendered, whatever role is reading. Delete the
  "newest-first" comment with it. (`mine` on the following lines orders by
  `created_at`, which the responses table does have, so only the counts half is
  wrong.)
- **Confidence:** HIGH — the view's column list is in the patch; the
  `is_nazim()` branch of `wall_select_circle` is quoted in `wall_provider`'s own
  `wallForCircle` doc.

### CORE-03 · "Recent attendance, newest first" is an arbitrary 50 rows
- **Severity:** MEDIUM
- **Category:** CORRECTNESS · also LIES
- **Where:** `lib/providers/members_provider.dart:186-215`
- **What goes wrong:** `memberAttendance` applies `.limit(kPageSize)` with **no
  `.order()`**, then sorts those 50 in Dart. For a member with more than 50
  attendance records — a weekly circle crosses that inside a year — the member
  detail screen's history block shows an arbitrary 50 of their history sorted
  among themselves, not their most recent 50. Same defect class as A30, in a
  file A30 did not touch.
- **Evidence:**
  ```dart
  /// One member's recent attendance, newest first.
  ...
      .eq('entity_id', entityId)
      .limit(kPageSize);
  ...
  // Ordered here rather than in SQL: PostgREST cannot ORDER BY a column of an
  // embedded table, and the page is 50 rows.
  ```
  The justification is about the *embedded* `programs.held_on`; the base table
  has its own `attended_at DATE NOT NULL DEFAULT CURRENT_DATE` and `created_at`
  (`supabase/00_schema.sql:300-301`), either of which orders correctly in SQL.
- **Fix:** `.order('attended_at', ascending: false)` before `.limit(kPageSize)`.
  Keep the Dart sort — it still resolves ties within a day by programme date.
- **Confidence:** HIGH

### CORE-04 · "Please call me" produces a task list nobody can open
- **Severity:** MEDIUM
- **Category:** REDUNDANT
- **Where:** `lib/providers/wall_provider.dart:273-312`
- **What goes wrong:** `RsvpAnswer.callMe` exists, its own doc calls it "the one
  a yes/no/maybe set cannot express … the difference is a person who would
  otherwise never get a phone call". The database side is built:
  `wall_callback_requests` is a `security_invoker` view that joins the phone
  number in and scopes itself by RLS (`supabase/99x_wall_replies.sql:96-120`).
  The Dart side is built: `callbackRequests` provider and a `CallbackRequest`
  model. **`callbackRequestsProvider` has zero references in `lib/` and zero in
  `test/`.** So a member taps "Please call me", it counts into `call_me_count`,
  and no screen anywhere lists who asked. Built at both ends, connected at
  neither — the third instance of this pattern in the wall feature alone.
- **Evidence:** `grep -rn callbackRequestsProvider lib test` → no matches
  outside the generated partner file.
- **Fix:** one screen or one section. The cheapest wiring is a section on the
  In-Charge's wall screen (`circle_wall_screen.dart` / `pocket_wall_screen.dart`)
  watching `callbackRequestsProvider`, each row a name + a `tel:` launch. No SQL
  and no provider change needed — the view already returns `full_name`, `phone`,
  `post_content` and `created_at`.
- **Confidence:** HIGH

### CORE-05 · Eight providers nothing watches — one of them was "fixed" this session
- **Severity:** MEDIUM
- **Category:** DEAD
- **Where:** eight sites, listed below
- **What goes wrong:** each of these is compiled, generated and reachable by
  name, and no widget, screen or other provider reads it:

  | provider | site | note |
  |---|---|---|
  | `isAwaitingProfile` | `auth_provider.dart:79` | **A29 was fixed here.** `BUG.md` records `!async.hasError` being added so "a member whose profile fetch merely failed was shown 'waiting for approval'". Nothing watches this getter, so that edit changed no screen. Whatever produces the waiting screen is `dashboardFor()` in `router.dart:214`, which does not consult it. The item should be reopened against the real path. |
  | `isAuthenticated` | `auth_provider.dart:73` | |
  | `requireProfile` | `auth_provider.dart:60` | doc: "it exists so screens stop writing `!` everywhere" — no screen uses it |
  | `circleLeaderboard` | `member_provider.dart:216` | superseded by `memberBoard` (118) |
  | `circlePrayerSupport` | `prayer_log_provider.dart:221` | see CORE-06a below |
  | `financeNotifier` | `finance_provider.dart:455` | doc: "kept for the Nazim's cockpit grid" — the grid does not read it |
  | `openTasks` | `tasks_provider.dart:83` | doc: "Drives the dashboard card" — no dashboard reads it |
  | `callbackRequests` | `wall_provider.dart:273` | see CORE-04 |

- **Evidence:** for each name, `grep -rlw <name>Provider lib test --include=*.dart`
  excluding `*.g.dart` returns either nothing or only the declaring file.
- **Fix:** delete `isAuthenticated`, `requireProfile`, `circleLeaderboard` and
  `financeNotifier` with their doc comments; correct the two lying comments on
  `openTasks` and `financeNotifier` if they are kept. Reopen A29 against
  `router.dart:214` / `WaitingDashboard`. `circlePrayerSupport` and
  `callbackRequests` are REDUNDANT rather than DEAD — see CORE-04 and CORE-06a.
- **Confidence:** HIGH

### CORE-06 · `RudadNotifier` — an unbounded ledger read that nothing watches, still documented as live
- **Severity:** MEDIUM
- **Category:** DEAD · also LIES
- **Where:** `lib/providers/rudad_provider.dart:63-82`
- **What goes wrong:** it selects **every Rudad ever filed** with three embeds
  and no bound. Its own doc says "Read by the Nazim's overdue-Rudad section,
  which needs the whole set". That section moved to `currentMonthRudad`, whose
  doc at `nazim_provider.dart:230` says so in as many words: *"It used to await
  `rudadNotifierProvider` — EVERY Rudad ever filed … an unbounded ledger
  download to render six activity rows."* The notifier was left behind. It is
  referenced only by two `ref.invalidate` calls inside its own file
  (`:342`, `:354`), so nothing ever builds it — which is the only reason the
  1000-row truncation it would suffer is not a live bug.
- **Evidence:**
  ```dart
  /// Read by the Nazim's overdue-Rudad section, which needs the whole set to
  /// work out who has NOT filed.
  @riverpod
  class RudadNotifier extends _$RudadNotifier {
  ```
- **Fix:** delete the class and the two `ref.invalidate(rudadNotifierProvider)`
  calls in `RudadActions.annotate` and `.acknowledgeYearly`. Both already
  invalidate `rudadYearProvider`, which is what the screens actually watch.
- **Confidence:** HIGH

### CORE-06a · `circle_prayer_support()` — a whole feature with a verification block and no reader
- **Severity:** MEDIUM
- **Category:** REDUNDANT
- **Where:** `lib/providers/prayer_log_provider.dart:211-256`
- **What goes wrong:** the SQL function exists and is hardened (its own
  verification block in `99z` §6 "fails if anyone widens it"), the provider
  exists, `PrayerSupportRow` exists, and the doc explains the privacy design at
  length — "Has not logged for eleven days" invites a phone call. Nothing opens
  it. The Circle In-Charge's pastoral follow-up list was built end to end and
  never put on a screen.
- **Evidence:** `grep -rn circlePrayerSupport lib test` → the declaration only.
- **Fix:** one card on `circle_dashboard.dart` (or a More tile at
  `${Routes.circle}/prayer-support` with a new route), watching
  `circlePrayerSupportProvider` and listing name + "N of 30 days" + a `tel:`
  action. No SQL change.
- **Confidence:** HIGH

### CORE-07 · `OrganizationRepository` — 11 of 15 methods have no callers, and the class doc says otherwise
- **Severity:** MEDIUM
- **Category:** DEAD · also LIES
- **Where:** `lib/core/repositories/organization_repository.dart:388-511`
- **What goes wrong:** the class doc claims *"Everything about 'who belongs
  where and holds what role' passes through here."* It does not.
  `fetchCircles`, `renameCircle`, `fetchPockets`, `renamePocket`,
  `fetchAllProfiles`, `fetchRoofkaProfiles`, `fetchCircleProfiles`,
  `updateProfileDetails`, `setMemberRank`, `setProfileActive` and `assignRole`
  have **zero call sites**. Every one of those operations is done by a provider
  calling `supabase` directly — `nazim_provider.dart:122/146/159/338`,
  `circles_provider.dart:399-435`, `pockets_provider.dart:534-572`. The next
  reader looking for the role-assignment path will read this file and find a
  method that is never executed.
- **Evidence:** `grep -rn "\.assignRole(" lib test --include=*.dart` → 0;
  same for the other ten.
- **Fix:** delete the eleven unused methods and rewrite the class doc to name
  what the file actually does (`fetchPendingPocketExpenses`, `approveExpense`,
  `reassignMemberToPocket`, `fetchBazmSummary` — the Bazm surface).
- **Confidence:** HIGH

### CORE-08 · Five model `toJson()` methods with no product callers
- **Severity:** MEDIUM
- **Category:** DEAD
- **Where:** `profile.dart:159`, `expense.dart:146`, `program.dart:107`,
  `rudad_report.dart:161`, `task.dart:80`
- **What goes wrong:** every write path in the app builds its payload map
  inline (`member_provider.dart:325`, `expense_admin_provider.dart:185`,
  `programs_provider.dart:165`, `rudad_provider.dart:280`,
  `tasks_provider.dart:304`). Not one calls a model's `toJson()`. The only
  references anywhere are two tests. `Profile.toJson`'s doc goes further and
  makes a security claim it cannot keep — *"This method exists so the app never
  sends one in the first place"* — while the app sends five maps built
  elsewhere. This is the same shape as the `isRegularMember` correction already
  recorded in `BUG.md`: a serialiser that is tested but never shipped.
- **Evidence:** `grep -rn "\.toJson()" lib --include=*.dart | grep -v '\.g\.dart'`
  returns one hit, and it is a comment (`auth_provider.dart:41`).
- **Fix:** either delete all five, or route the five inline maps through them —
  but not both halves left as they are, because the doc comments currently
  describe a guarantee nothing enforces. Deleting is the smaller diff;
  `Program.toJson`'s "`attendance` is DELIBERATELY ABSENT" warning should move
  to `ProgramsNotifier.logProgram`, which is where the map is actually built.
- **Confidence:** HIGH

### CORE-09 · `ProfileAdmin.updateDetails` writes nothing since patch 111, and still says it does
- **Severity:** MEDIUM
- **Category:** DEAD · also LIES
- **Where:** `lib/providers/nazim_provider.dart:73-115`
- **What goes wrong:** `supabase/111_names_are_your_own_and_nudges_are_the_nazims.sql:48`
  drops `profiles_update_nazim`, so a Nazim's UPDATE on someone else's
  `profiles` row now matches zero rows. The patch says so — *"The Dart is left
  in place and will simply affect zero rows; the screen that calls it is being
  retired separately."* The screen was retired (`updateDetails` has no callers),
  but the method and its class doc were not. The doc still reads
  *"UPDATE — full_name and phone only"* as a live Nazim capability, and the
  method comment says *"Correct someone's name or phone. Nothing else is
  writable."* — which now means "nothing at all is writable".
- **Evidence:** `grep -rn "updateDetails" lib --include=*.dart` → the
  declaration only. Patch 111's verification block asserts the policy is gone
  (`111…sql:101-104`).
- **Fix:** delete `updateDetails` and rewrite the CRUD table in the class doc so
  UPDATE reads "none — a name belongs to its owner since `111`".
- **Confidence:** HIGH

### CORE-10 · The whole `rudad-reports` bucket has no reader and no writer
- **Severity:** MEDIUM
- **Category:** REDUNDANT
- **Where:** `lib/core/storage.dart:217-251`
- **What goes wrong:** `uploadRudadPdf` and `signedRudadUrl` have zero callers
  in `lib/` and `test/`. Behind them sits a private Storage bucket with its own
  RLS policies (`supabase/99i_library.sql:121+`) whose read rule — "the first
  folder segment must be `auth.uid()`" — is documented in the Dart at length,
  and `99g_rudad.sql:38` lists the bucket as a deliverable. No Rudad is ever
  rendered to PDF or filed. Meanwhile `acknowledge_yearly_rudad` schedules the
  monthly reports for deletion ten days later, so the yearly rollup is the last
  copy of that year's work and it exists only as JSONB.
- **Evidence:** `grep -rn "uploadRudadPdf\|signedRudadUrl" lib test` → the two
  declarations.
- **Fix:** a "Save as PDF" action on `nazim_rudad_viewer.dart` and on the
  in-charge's own filed report: render the canvas to bytes and call
  `uploadRudadPdf(userId: currentUserId!, year: r.year, reportType: r.reportType, bytes: …)`,
  storing the returned path on the row (a column is needed) or signing it on
  demand. Nothing in SQL or Storage has to change.
- **Confidence:** HIGH for the dead code; MEDIUM on the fix shape, which depends
  on whether the owner wants the yearly Rudad archived at all.

### CORE-11 · `org_settings` is read-only in the app, and the doc promises a settings screen
- **Severity:** MEDIUM
- **Category:** LIES · also REDUNDANT
- **Where:** `lib/providers/settings_provider.dart:10-27`
- **What goes wrong:** the doc says *"Now it reads from the database, and the
  Nazim can change it from a settings screen without involving a developer."*
  There is no such screen and no write path: `org_settings` appears in exactly
  one query in the whole of `lib/`, and it is a `SELECT`. The organisation's
  display name — stamped into every filed PDF and CSV via `orgName` →
  `monthlyReportData` — still requires a developer (or a SQL console) to change.
- **Evidence:**
  ```
  $ grep -rn "org_settings" lib --include=*.dart
  lib/providers/settings_provider.dart:25:  final data = await supabase.from('org_settings').select('key, value');
  ```
- **Fix:** either add the missing tile — one text field on
  `nazim_more_screen.dart` writing `org_settings` (`area_name`) and invalidating
  `orgSettingsProvider` — or correct the comment to say the value is
  SQL-managed. The first is the smaller lie to remove.
- **Confidence:** HIGH

### CORE-12 · A failed loan page is an unhandled async error — the exact defect A39 fixed next door
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `lib/providers/library_provider.dart:196-209`
- **What goes wrong:** `PagedLoans.loadMore` restores the flag and then
  `rethrow`s. Its only caller is `PagedListView`, which fires it from a
  post-frame callback and **drops the returned Future**
  (`widgets/paged_list_view.dart:71`: `addPostFrameCallback((_) => onLoadMore())`).
  So a dropped connection while the librarian scrolls `/library/loans` (or the
  Nazim's `/nazim/library` overlay, same provider) throws into the zone with no
  UI attached. `AuditLog.loadMore` had this and was fixed —
  `audit_provider.dart:516-522` carries the note *"NO RETHROW. This used to
  rethrow … the only caller is a scroll listener that does not await"* — and the
  identical body in `library_provider` was not changed.
- **Evidence:**
  ```dart
  } catch (_) {
    state = AsyncData(current.copyWith(isLoadingMore: false));
    rethrow;
  }
  ```
- **Fix:** drop the `rethrow`, matching `audit_provider.dart:521`.
- **Confidence:** HIGH

### CORE-13 · `onTokenRefresh` gains a listener on every launch and every account switch
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `lib/core/push_service.dart:135`
- **What goes wrong:** `registerForCurrentUser()` ends with
  `_messaging.onTokenRefresh.listen(_send);` and the subscription is never held
  or cancelled. `app.dart` calls this method twice per launch path — once from
  the post-frame callback (`:49`) and again from the `ref.listen` on
  `currentProfileProvider` (`:72`) — and again on every sign-out/sign-in. On a
  shared handset (the pocket's one device, which this codebase designs for
  explicitly) the listeners accumulate for the process's life, and every FCM
  token rotation then fires `register_device` once per accumulated listener.
  The RPC is an idempotent upsert so no row is corrupted, but this is an
  unbounded leak on the one path the app is expected to run for hours.
- **Evidence:**
  ```dart
  final token = await _messaging.getToken();
  if (token == null) return;
  await _send(token);
  _messaging.onTokenRefresh.listen(_send);
  ```
- **Fix:** hold it in a `static StreamSubscription<String>? _refreshSub;` and
  `_refreshSub?.cancel()` before re-subscribing — the same shape
  `ConnectivityService._sub` already uses in this codebase
  (`core/connectivity_service.dart:13, 24-25`).
- **Confidence:** HIGH

### CORE-14 · Approving a budget extension refreshes today's month, not the request's
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `lib/providers/budget_provider.dart:138-147`
- **What goes wrong:** `decide()` invalidates `budgetsForMonth(now.year,
  now.month)`. A request carries its own `year`/`month`
  (`models/budget.dart:159-160`) and one filed late for the previous month — the
  common case, since the overrun is discovered when the month is being closed —
  leaves the Nazim's budget list for that month showing the *old* ceiling and
  the same scope still marked over, with the RPC having already moved it. Two
  screens then disagree about a money figure until the app restarts.
  `BUG.md`'s header claims "56 of 57 A items are resolved"; this is the fourth
  bullet of A34 and is still exactly as written there.
- **Evidence:**
  ```dart
  ref.invalidate(budgetExtensionsProvider);
  final now = DateTime.now();
  _refresh(now.year, now.month);
  ```
- **Fix:** `decide()` needs the request, not just its id — take
  `BudgetExtensionRequest request` (every caller has it) and call
  `_refresh(request.year, request.month)`.
- **Confidence:** HIGH

### CORE-15 · The statement's INFLOW column does not add up
- **Severity:** MEDIUM
- **Category:** CORRECTNESS · also LIES
- **Where:** `lib/core/finance_report.dart:135-143` (CSV) and `:316-326` (PDF)
- **What goes wrong:** both formats print, under the heading INFLOW:
  Aanat, Fund, Zaati Aanat (and its two parts), **Zakat Received**, then a rule,
  then `TOTAL INFLOW` — which is `aanat + fund + zaatiAanat` and deliberately
  excludes Zakat (`:97`). A Nazim adding the four printed lines gets a different
  number from the total printed under them, and nothing in that block says why.
  The file's own doc for the sections below the balance says they exist so a
  reader can "check it without doing subtraction in their head" (`:151-154`) —
  the INFLOW block is the one place where they have to. The ZAKAT section 20
  points lower explains the exclusion, but by then the column has already been
  read.
- **Evidence:**
  ```dart
  ['  Zaati Aanat', r.zaatiAanat],
  ['    Rufaqa', r.zaatiRufaqa],
  ['    Karkunan', r.zaatiKarkunan],
  ['  Zakat Received', r.zakatReceived],
  ['TOTAL INFLOW', r.totalInflow],      // == aanat + fund + zaatiAanat
  ```
  `test/core/ring_fenced_money_test.dart:227` checks that *no line claims Zakat
  or Markaz is part of the OUTFLOW total* — the inflow side has no such test.
- **Fix:** move the `Zakat Received` line out of the INFLOW block (it already
  appears, correctly, as "Received this month" in the ZAKAT section) or label it
  `'  Zakat Received (held — not in the total below)'`. Add the mirror of the
  existing outflow assertion to `ring_fenced_money_test.dart`.
- **Confidence:** HIGH

### CORE-16 · The Zakat year list is unpaged in the file that documents why it must not be
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `lib/core/repositories/zakat_repository.dart:240-251`
- **What goes wrong:** `fetchZakatForYear` is a plain unbounded select.
  `fetchZakatTotalsAllTime`, thirty lines below it, pages in 1000-row windows
  and explains exactly why: *"a plain select would quietly start understating
  the debt … the figure would simply stop growing and nothing would say why."*
  Past 1000 transactions in one year the Zakat screen's list is truncated while
  the OUTSTANDING card above it comes from `zakat_balance_for_year` (a
  server-side SUM) and stays correct — so the two visibly disagree, on the one
  screen this file's header calls "the mistake the whole screen exists to
  prevent", with no error anywhere.
- **Evidence:**
  ```dart
  final data = await _client.from('zakat_transactions').select('*')
      .gte('transaction_date', from).lt('transaction_date', to)
      .order('transaction_date', ascending: false);
  ```
- **Fix:** page it with the same 1000-row window loop already written directly
  below, or scope the screen by month the way the collection tabs are.
- **Confidence:** MEDIUM — needs a branch logging >1000 Zakat transactions in a
  year, which is not today. Filed because the repository already treats this
  exact ceiling as a correctness bug rather than a speed one.

### CORE-17 · The dark accent is measured against the ground and used as text on cards
- **Severity:** MEDIUM
- **Category:** LIES
- **Where:** `lib/app/theme.dart:133-140`
- **What goes wrong:** the token's doc makes a measured claim — *"the same hue
  lifted until it clears body text at 4.95:1, so one token is safe everywhere
  the app already uses `context.accent`"* — and the measurement is against
  `colorDarkBg` (#02060E). Recomputed: 4.94:1 there, correct. But
  `context.accent` is used 56 times in `lib/`, and most of those sit on
  `context.cardSurface` = `colorDarkCard` (#0D1728), where it measures
  **4.37:1** — below the 4.5:1 AA floor for body text. `section_header.dart:96`
  and `rsvp_answers_sheet.dart:109` use it as a text colour inside cards. The
  claim is not wrong about the number it measured; it is wrong about the surface
  the token is used on, which is what the sentence after it asserts.
- **Evidence:** recomputed WCAG ratios for #2E7BE8 — on #02060E: 4.94; on
  #080F1C: 4.67; on #0D1728: **4.37**. (Every other ratio asserted in this file
  was recomputed and holds: 3.04 vs "3.07", 6.69 vs "6.6", 17.40, 9.58, 5.19.)
- **Fix:** lift `colorDarkAccent` one more step until it clears 4.5:1 on
  `colorDarkCard` (#3A85EC measures 4.68 there), or narrow the doc claim to
  "safe on the ground; icons and fills only on a card". The token is the right
  place — this is one constant, not 56 call sites.
- **Confidence:** HIGH on the arithmetic; MEDIUM on severity, since 4.37 vs 4.5
  is a marginal miss and not the 2.69:1 failure A47 fixed.

### CORE-18 · An expired invitation stays answerable when RLS hides the programme row
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `lib/providers/wall_provider.dart:111-117`, with `:170-179`
- **What goes wrong:** `invitationClosed` returns **false** when `programHeldOn`
  is null, and `programHeldOn` comes from the `programs(name, held_on)` embed,
  which the class's own doc notes "is subject to the reader's own RLS on
  `programs`, so somebody who can see the POST but not the programme row gets a
  null here". So the expiry check fails OPEN for exactly the reader who cannot
  resolve it: the strip stays live, `wall_post_card.dart:227` passes `onRespond`
  through, and the tap records a real answer into the tally the In-Charge reads
  as expected attendance — the defect item 10a was raised to fix.
- **Evidence:**
  ```dart
  bool get invitationClosed {
    final held = programHeldOn;
    if (held == null) return false;
  ```
- **Fix:** distinguish "this post announces nothing" from "I could not read the
  programme". `programId != null && programHeldOn == null` means the embed was
  refused: close the invitation in that case rather than opening it. A post with
  `asks_rsvp` and a null `program_id` legitimately has no expiry and keeps the
  current behaviour.
- **Confidence:** MEDIUM — I could not name a role that reaches it today
  (`prog_select_member` covers a member's own circle, `prog_select_org` covers
  org gatherings, and the pocket wall is In-Charge-only), so this is a missing
  guard on a path nobody hits yet rather than a live bug. It becomes live the
  first time a wall is shown to a wider audience than its programme is.

### CORE-19 · Every realtime callback tears its own socket down and rebuilds it
- **Severity:** LOW
- **Category:** CORRECTNESS
- **Where:** `lib/core/realtime.dart:24-44`
- **What goes wrong:** `refreshOnChange` subscribes inside `build` and its
  callback is `ref.invalidateSelf()`. Invalidating re-runs `build`, which
  disposes the channel (`ref.onDispose(removeChannel)`) and subscribes a new
  one. This is the structure A35 was raised against in
  `notifications_provider.dart` — *"every arriving notification tore the socket
  down and built a new one, and anything that arrived during the gap was lost"*
  — and it is the shape of every one of the 30 subscriptions in this app. It is
  mostly harmless here because the rebuild re-runs the whole query and catches
  up; the narrow race is a write that lands after the new query's snapshot but
  before the new channel's join is acked, which then goes unseen until the next
  event. `financeRevision` amplifies it: one finance write rebuilds **seven**
  channels at once (`finance_provider.dart:168-180`).
- **Evidence:**
  ```dart
  callback: (_) => ref.invalidateSelf(),
  ...
  ref.onDispose(() => supabase.removeChannel(channel));
  ```
- **Fix:** the notifications provider already solved this — keep the channel in
  a field keyed on what it is subscribed to and skip re-subscribing when the key
  is unchanged (`notifications_provider.dart:634-657`). Porting that into
  `refreshOnChange` needs a notifier rather than a free function, so it is not a
  one-liner; filed LOW because the re-query makes the loss self-healing in
  almost every case.
- **Confidence:** MEDIUM — the race is real but narrow, and I have not observed
  it.

### CORE-20 · The adhan preview notification survives turning the adhan off
- **Severity:** LOW
- **Category:** CORRECTNESS
- **Where:** `lib/core/adhan_alarm.dart:312-321` with `:298-304`
- **What goes wrong:** `preview()` posts at id `_idBase - 1` (899999), and
  `cancelAll()` walks `_idBase .. _idBase + _idRange` (900000–900099). The
  preview is deliberately outside the range, so a user who taps Test and then
  switches every prayer off is left with an "Adhan — This is how the reminder
  will sound" notification in the tray that nothing in the app can clear.
- **Evidence:** `await _plugin.show(_idBase - 1, 'Adhan', …)` against
  `for (var i = _idBase; i < _idBase + _idRange; i++) await _plugin.cancel(i);`
- **Fix:** move the preview to `_idBase + _idRange - 1` (still inside the class's
  own range, still clear of the 35 scheduled ids) so `cancelAll` reaches it.
- **Confidence:** HIGH

### CORE-21 · `RudadReport` says the canvas is a WebView
- **Severity:** LOW
- **Category:** LIES
- **Where:** `lib/models/rudad_report.dart:6-7`
- **What goes wrong:** *"[canvasData] holds the filled Rudad form as JSONB,
  posted by the WebView canvas in BUILD_13."* There is no WebView anywhere in
  the project — the canvas is a Flutter `Stack` over the scanned form
  (`features/rudad/rudad_canvas_screen.dart`), and `pubspec.yaml` declares no
  webview package. A reader chasing a JS bridge that does not exist is the cost.
- **Evidence:** `grep -rn webview lib pubspec.yaml` → no matches.
- **Fix:** "posted by the native canvas in BUILD_13".
- **Confidence:** HIGH

### CORE-22 · `Profile`'s own doc contradicts itself about the column grant
- **Severity:** LOW
- **Category:** LIES
- **Where:** `lib/models/profile.dart:17, 155-157, 162-167`
- **What goes wrong:** two small drifts in the file every role decision reads
  from. (a) `:155-157` says *"`UPDATE` on `profiles` is granted only on
  `full_name` and `phone`"*, and ten lines later `:162-167` explains that `99s`
  §3a extended it to `avatar_url` — which the method then writes. One doc
  comment, two answers, about a security-relevant grant. (b) `:17` documents
  `role` as *"'nazim' | 'roofka' | 'member'"* while `:81` adds `isGuest =>
  role == 'guest'`, a fourth value the same file relies on.
- **Evidence:** the two comments are 3 and 8 lines apart in the same doc block.
- **Fix:** one sentence each — the grant is `(full_name, phone, avatar_url)`;
  the role enum has four values.
- **Confidence:** HIGH

### CORE-23 · The sign-out warning counts other people's queued work
- **Severity:** LOW
- **Category:** CORRECTNESS
- **Where:** `lib/core/offline_queue_service.dart:236-237`, read by
  `lib/core/session_service.dart:22`
- **What goes wrong:** `pendingCount` is `_box.length` — every row in the Hive
  box, regardless of the `uid` stamped on it. `syncPending` correctly skips and
  **leaves in place** rows belonging to anyone else (`:164`), so on a shared
  handset those rows persist. The sign-out dialog then tells person B that
  "3 changes have not reached the server yet. They stay on this device and sync
  the next time someone signs in here" when all three are person A's and B's own
  work is fully synced. On the same device this warning never goes away.
- **Evidence:**
  ```dart
  static int get pendingCount => Hive.isBoxOpen(_boxName) ? _box.length : 0;
  ```
  against `if (owner != null && owner != me) continue;` in `syncPending`.
- **Fix:** count only rows whose decoded `uid` is null or equal to
  `currentUserId`, mirroring the replay filter.
- **Confidence:** HIGH

### CORE-24 · `circleJoinRequests` is an unbounded ledger read scoped only by RLS
- **Severity:** LOW
- **Category:** CORRECTNESS
- **Where:** `lib/providers/circle_ic_provider.dart:71-82`
- **What goes wrong:** no `.limit()` and no status filter — every join request
  the circle has ever received, decided or not. `circle_join_requests` grows
  with time and never shrinks (the provider's own doc keeps rejected rows
  deliberately, and re-applying creates a second row). Past 1000 rows PostgREST
  truncates silently. It is ordered newest-first so the pending rows survive
  longest, which is why this is LOW and not MEDIUM. The circle scope itself is
  correct — `cjr_select_circle_ic` narrows it and no other role has a policy —
  but that also means the query is one policy change away from returning the
  whole org's requests.
- **Evidence:**
  ```dart
  .from('circle_join_requests')
  .select('*, profiles!circle_join_requests_requester_id_fkey(full_name, phone)')
  .order('created_at', ascending: false);
  ```
- **Fix:** `.limit(kPageSize)` — the screen shows pending requests and a short
  recent history, not an archive.
- **Confidence:** HIGH on the unboundedness; the 1000-row ceiling is years away
  for one circle.

## Coverage

**Read in full (every line):**

- `lib/providers/` — all 36 non-generated files: `adhan_settings`,
  `announcements`, `audit`, `auth`, `bazm`, `book_request`, `budget`,
  `circle_ic`, `circle_ledger`, `circles`, `collection`, `connectivity`,
  `expense_admin`, `finance`, `finance_attention`, `gamification`, `leaderboard`,
  `library`, `member`, `members`, `month_close`, `nazim`, `notifications`,
  `nudge`, `pocket_ic`, `pockets`, `prayer_log`, `programs`, `promotions`,
  `rudad`, `search`, `settings`, `tasks`, `titles`, `wall`, `zakat`.
- `lib/core/` — `realtime`, `supabase_service`, `supabase_config`, `paged`,
  `session_service`, `connectivity_service`, `secure_session_storage`,
  `timeout_http_client`, `push_service`, `adhan_alarm`, `offline_queue_service`,
  `storage`, `finance_report`, `prayer_schedule`, `islamic_calendar`, and all
  four `repositories/`.
- `lib/app/app.dart`, `lib/app/router.dart` (all 963 lines).
- `lib/models/` — `profile`, `expense`, `program`, `org_member`, `rudad_report`,
  `budget`, `task`, `book`, `book_loan`, `achievement`.
- `lib/widgets/` — `rsvp_bar`, `wall_post_card`, `paged_list_view`, `app_header`,
  `daily_hadith_card` (the selection logic), plus `achievement_overlay`,
  `cockpit_card`, `compose_sheet`, `lottie_player`, `rename_sheet`,
  `success_animation`, `wall_composer` around their lifecycle code.

**Skimmed, not read line by line:**

- `lib/app/theme.dart` (1,395 lines). I read its token block and the
  `AppSurfaces` extension, and instead of reading the rest I **recomputed every
  contrast ratio it asserts** (six of them). Five hold to two decimal places;
  the sixth is CORE-17. The `ThemeData` construction below line 700 — button
  shapes, input decoration, chip themes — I did not audit. Nothing there can
  produce a wrong number, but a layout or overflow defect could hide in it.
- `lib/core/app_feedback.dart`, `money.dart`, `search_query.dart`,
  `csv_export.dart`, `book_download.dart`, `debounce.dart`, `ordinal.dart`,
  `qibla_guidance.dart`, `prayer_location.dart`, `leaderboard_period.dart` —
  read in a batch, scanned rather than studied. All ten are small pure
  functions already covered by the first audit (A3, A6, A7, A8, A21, A23) and I
  found nothing new; I would not claim the same confidence in them as in the
  providers.
- `lib/models/leaderboard_standing.dart`, `leaderboard_detail.dart`,
  `circle.dart`, `pocket.dart`, `announcement.dart`, `member_engagement.dart`,
  `ceremonial_title.dart` — read partially. I checked every `as int?` /
  `as num?` cast across all 16 models mechanically (A51's class is clean) and
  every `toJson()` (CORE-08), but did not study the display getters in these
  seven.

**Not opened:**

- ~30 of the 45 files in `lib/widgets/` were never opened as whole files:
  `app_card`, `app_mark`, `avatar`, `achievement_banner`, `activity_row`,
  `announcement_banner`, `budget_bar`, `budget_section`, `cockpit_grid`,
  `csv_export_button`, `dashboard_header` (partial), `empty_state`, `entrance`,
  `entity_avatar_picker`, `error_state`, `geometric_divider`,
  `geometric_pattern_overlay`, `icon_medallion`, `membership_banner`,
  `milestone_badge`, `month_chips`, `more_tile`, `nudge_banner`,
  `offline_banner`, `prayer_check_card`, `prayer_times_widget`,
  `primary_button`, `progress_card`, `quick_actions_row`, `rsvp_answers_sheet`,
  `section_header`, `shared_more_tiles`, `shimmer_list`, `stat_counter`,
  `status_badge`, `streak_badge`, `task_card`. They were covered by three
  mechanical sweeps — controllers/timers/subscriptions and their `dispose`
  (all clean), `context.accent` usage (fed CORE-17), and division/null-bang
  patterns (clean) — and by whatever they exposed at their call sites in the
  providers I did read. **This is the weakest part of my coverage.** These are
  presentational and mostly `StatelessWidget`, which is why I spent the budget
  on `lib/providers/` instead, but a layout, text-scale or wrong-callback defect
  in any of them would not have been caught by what I did.
- `lib/app/theme.dart` below line ~700, as above.
- `*.g.dart` — skipped as instructed. Two findings (CORE-05, CORE-08) are about
  `@riverpod`-annotated declarations and are filed against the partner file.

**Checks I ran that produced nothing, worth recording so nobody redoes them:**

- **Realtime publication vs subscription.** Every one of the 30
  `refreshOnChange` call sites names a table, and all 14 distinct tables
  (`org_members`, `programs`, `attendance_records`, `book_requests`,
  `wall_posts`, `announcements`, `aanat_collection`, `fund_collection`,
  `zaati_aanat_collection`, `special_cause_collections`, `expenses`,
  `month_closes`, `opening_balances`, `finance_members`, `finance_muawineen`)
  appear in an `ALTER PUBLICATION supabase_realtime ADD TABLE` in `109`, `112`,
  `115`, `99h`, `99p`, `99t` or `99u`. No subscription points at a view. No
  unfiltered subscription except the four that are deliberate and documented
  (`org_members`, `announcements`, `pendingBookRequests`, and the seven inside
  `financeRevision`); `orgWall` is unfiltered but org posts are a handful.
- **Routes.** Every registered route in `router.dart` is pushed from somewhere,
  including the ones only reachable through `${Routes.x}/sub` interpolation
  (I resolved those by hand). No route is orphaned and I found no push to a
  path that does not exist — `test/app/navigation_targets_test.dart` is holding.
- **Queries relying on RLS for correctness.** I checked every `.from()` in
  `lib/providers/` for a scope column the query omits. `circleWall`,
  `myCircleWall`, `myPocketWall`, `wallForCircle` and `orgWall` all carry their
  own scope filter now. The two that still rely on a policy are CORE-02
  (`wall_rsvp_counts`, and it is wrong for a Nazim) and CORE-24
  (`circle_join_requests`, and it is currently right).
- **Provider families.** No family is keyed on a value that defeats the cache —
  every key is a `String` id or an `int` period, and the record-keyed families
  (`programsInYear`, `standingDetail`, `memberAttendance`) get generated
  equatable keys.
- **Disposal.** Every `AnimationController`, `TextEditingController` and
  `RealtimeChannel` in `lib/widgets/` and `lib/providers/` is disposed. The one
  leak is CORE-13, in `lib/core/`.
- **`AdhanAlarm.isSupported` being Android-only** — not reported, per the brief.


---

# FEAT-B — shared, nazim, member, pocket, circle, auth (17.8k lines)


Scanned: all 64 non-generated `.dart` files in `lib/features/shared/` (14),
`lib/features/nazim/` (19), `lib/features/member/` (5), `lib/features/pocket/`
(7), `lib/features/circle/` (8), `lib/features/auth/` incl. `onboarding/` (8),
and `lib/features/waiting/`, `lib/features/splash/`, `lib/features/guest/` (3)
— every file, read in full, none skimmed. Cross-referenced against
`lib/widgets/app_bottom_nav.dart`, `lib/app/router.dart` and
`test/app/navigation_targets_test.dart` where a features-file's own comment or
behaviour made a cross-file claim (tab indices, route guards, the push/go
guard test). Also compared against `AUDIT.md` Pass 5/6 and `BUG.md`'s Round-3
fixes to avoid re-reporting closed items.

## Findings

### FEAT-B-01 · A Bazm In-Charge's search results silently bounce them home instead of opening attendance
- **Severity:** HIGH
- **Category:** CORRECTNESS
- **Where:** `lib/features/shared/search_screen.dart:59-64` (the bug), cross-checked against `lib/app/router.dart:184-185` (`dashboardFor`), `lib/app/router.dart:231-239` (`isRouteAllowed`) and `lib/app/router.dart:659-703` (`Routes.bazm`'s registered children).
- **What goes wrong:** `_attendanceRoot` sends a Bazm In-Charge to `Routes.pocket` (`/pocket`) for a programme found via search:
  ```dart
  String? _attendanceRoot(Profile p) {
    if (p.isNazim) return Routes.nazim;
    if (p.isCircleIncharge) return Routes.circle;
    if (p.isBazmIncharge || p.isPocketIncharge) return Routes.pocket;
    return null;
  }
  ```
  But `dashboardFor(profile)` (`router.dart:184`) resolves a Bazm In-Charge's own root to `Routes.bazm` (`/bazm`), not `/pocket` — and `isRouteAllowed` (`router.dart:231-239`) only lets a profile under its *own* `dashboardFor` root or a shared prefix. `/pocket` is not in `_sharedPrefixes` (`router.dart:156-174`), so `_isUnder('/pocket/attendance/<id>', '/bazm')` is false. The redirect at `router.dart:316` then sends the Bazm In-Charge straight back to `dashboardFor(profile)` — their own dashboard — the instant they tap a programme result. `Routes.bazm`'s own registered children (`router.dart:659-703`: `pockets`, `members/add`, `expenses`, `rudad`, `budget`, `more`) have no `attendance/:programId` route at all, so there is no route this role could correctly be sent to under `/pocket` or `/bazm` from here.
  This is the exact shape of the honours bug (`router.dart`'s own comment on items 11/12): "the redirect quietly sends the user to their dashboard instead, so it presents as a button that goes to the wrong screen." A Bazm In-Charge searching for a programme and tapping the result is bounced home with no error and no clue why.
- **Evidence:**
  ```dart
  // search_screen.dart:59-64
  String? _attendanceRoot(Profile p) {
    if (p.isNazim) return Routes.nazim;
    if (p.isCircleIncharge) return Routes.circle;
    if (p.isBazmIncharge || p.isPocketIncharge) return Routes.pocket;
    return null;
  }
  // router.dart:184-185
  if (profile.isBazmIncharge) return Routes.bazm;
  if (profile.isPocketIncharge) return Routes.pocket;
  ```
- **Fix:** Give `_attendanceRoot` a Bazm case of its own (`Routes.bazm`), and register an `attendance/:programId` route under `Routes.bazm` (mirroring the one under `Routes.pocket`) so it has somewhere correct to send them — or, if the Bazm In-Charge is meant to open the Pocket In-Charge's copy, add `/pocket` (or specifically `/pocket/attendance`) to a scoped allowance for Bazm In-Charge in `isRouteAllowed`.
- **Confidence:** HIGH — traced the exact guard/redirect chain in `router.dart` and confirmed `/bazm` has no attendance child route.

### FEAT-B-02 · "Add Member" from the Pocket roster pushes nothing — it replaces the stack, stranding the In-Charge on the new screen
- **Severity:** HIGH
- **Category:** CORRECTNESS
- **Where:** `lib/features/pocket/pocket_members_screen.dart:64-65`
- **What goes wrong:** The FAB on the Pocket In-Charge's own member roster navigates with `context.go(...)`, not `context.push(...)`:
  ```dart
  onPressed: () => context.go(
      '${Routes.pocket}/members/add?pocket=${profile.pocketId ?? ''}'),
  ```
  `go()` **replaces the entire navigation stack**, so `Navigator.of(context).canPop()` is false on the destination. `AddPocketMemberScreen` (`lib/features/bazm/add_pocket_member_screen.dart:86-87`) is a bare `Scaffold` with an `AppHeader` and no `RoleShell` — no bottom nav — and `AppHeader`'s own back chevron (`lib/widgets/app_header.dart:276-278`) renders nothing when `canPop()` is false. So a Pocket In-Charge who taps "Add Member" from the roster lands on a screen with **no back button and no bottom nav** — the exact dead-end BUG.md's Round-3 "item 14" fix eliminated everywhere else in the app (`context.go` × 188 → `push` × 136, `go` × 52, with a guard test added specifically for this).
  The identical destination, reached from `PocketMoreScreen` (`lib/features/pocket/pocket_more_screen.dart:53`), was hand-fixed in that same Round-3 pass and carries a comment explaining exactly this: *"`push`, NOT `go`. This was the last drill-down in the app still replacing the stack — item 14's bug class... The existing drill-down guard test missed it because its pattern does not match a target carrying a query string."* That comment describes precisely the second, still-broken call site in `pocket_members_screen.dart` — the fix landed on one entry point to this screen and missed the other one to the very same route.
- **Evidence:**
  ```dart
  // pocket_members_screen.dart:60-66
  floatingActionButton: FloatingActionButton.extended(
    onPressed: () => context.go(
        '${Routes.pocket}/members/add?pocket=${profile.pocketId ?? ''}'),
    icon: const Icon(Icons.person_add_alt),
    label: const Text('Add Member'),
  ),
  ```
  ```dart
  // pocket_more_screen.dart:48-54 — the sibling call site, already fixed
  onTap: () => context.push(
      '${Routes.pocket}/members/add?pocket=${profile?.pocketId ?? ''}'),
  ```
- **Fix:** Change `context.go(` to `context.push(` at `pocket_members_screen.dart:64`.
- **Confidence:** HIGH — verified `AddPocketMemberScreen`'s Scaffold has no `RoleShell`, and `AppHeader`'s back button is conditioned on `canPop()`.

### FEAT-B-03 · The Nazim's own dashboard tab-switcher pushes instead of replacing — and evades the very guard test written to catch this
- **Severity:** HIGH
- **Category:** CORRECTNESS
- **Where:** `lib/features/nazim/nazim_dashboard.dart:194-209`
- **What goes wrong:** Every other role's bottom-nav tab switcher is a top-level `void xxxTab(BuildContext context, int index)` function that uses `context.go(...)` for every case — `circleTab` (`circle_dashboard.dart:316`), `pocketTab` (`pocket_dashboard.dart:267`), `memberTab` (`member_dashboard.dart:547`), and `nazimTab` (`nazim_circles_screen.dart:274`, used by every *other* Nazim screen — circles, members, wall, more, programs, bazm, statements). `NazimDashboard` alone does not call the shared `nazimTab` for its own bottom nav — it defines a private method that mixes `go` and `push`:
  ```dart
  void _onTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go(Routes.nazim);
      case 1:
        context.push('${Routes.nazim}/circles');
      case 2:
        context.push(Routes.leaderboard);
      case 3:
        context.push('${Routes.nazim}/members');
      case 4:
        context.push('${Routes.nazim}/more');
    }
  }
  ```
  Tapping any tab other than "Dashboard" from the Nazim's home screen **pushes** the destination on top of the Dashboard instead of replacing the stack. That is precisely the anti-pattern `test/app/navigation_targets_test.dart`'s `'bottom-nav tab switchers replace the stack, never push onto it'` test exists to catch — its own comment says "a `*Tab(BuildContext, int)` switcher changes which ROOT you are on, so it must replace the stack — `push` there would pile dashboards on top of each other."
  **The guard test does not catch this one.** Its detector is `RegExp(r'^void [a-zA-Z]*Tab\(BuildContext')` matched against each raw source line (`navigation_targets_test.dart:65`). `_onTab` fails on two counts: it is an indented **method inside a class** (the line does not start with `void` at column 0), and its name starts with an underscore, so `[a-zA-Z]*` — letters only — cannot match the leading `_`. The check reports zero offenders while this violation sits in the repository; a "check that passes for the wrong reason," the exact failure mode this project has hit before.
  Concretely: a Nazim who taps "Members" (or Circles/Leaderboard/More) from their own Dashboard gets a screen that — unlike every other tab-root in the app — shows a back chevron (because `canPop()` is now true), and pressing it pops back to the Dashboard instead of doing nothing. Tapping tabs again from that screen uses the correctly-implemented shared `nazimTab`/`go`, so the stack self-heals on the *next* tap — but the first hop off the Dashboard is inconsistent with the rest of the app and is unreachable to the regression test that was written specifically to prevent this class of bug.
- **Evidence:**
  ```dart
  // nazim_dashboard.dart:194-209
  void _onTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go(Routes.nazim);
      case 1:
        context.push('${Routes.nazim}/circles');
  ```
  ```dart
  // test/app/navigation_targets_test.dart:65 — the regex that misses it
  if (RegExp(r'^void [a-zA-Z]*Tab\(BuildContext').hasMatch(lines[i])) {
  ```
- **Fix:** Delete `_onTab` and call the existing top-level `nazimTab(context, i)` from `NazimDashboard`'s `RoleShell.onTabSelected`, exactly as every other Nazim screen already does — this also removes a second, drifted implementation of the same switch statement.
- **Confidence:** HIGH — traced the guard test's regex against the exact method signature and confirmed it cannot match on either the indentation or the `_` prefix.

### FEAT-B-04 · `MemberStreakCard` — a fully built progress card no member ever sees
- **Severity:** MEDIUM
- **Category:** DEAD
- **Where:** `lib/features/member/member_dashboard.dart:414-545`
- **What goes wrong:** `MemberStreakCard` (~130 lines: streak headline, a progress bar toward the next milestone tier, and a "personal best" line) is a complete, polished widget with its own doc comment explaining why it replaced an earlier hand-rolled card. Nothing in the shipping app builds it any more — `MemberDashboard.build()` composes its progress band from `PrayerCheckCard` + the private `_GatheringLine` instead (`member_dashboard.dart:136-144`). The only remaining reference in the whole repository is `test/design_preview_test.dart:716-720`, which renders it purely for a design-preview golden. A reader following the class from the dashboard has no path to it; a reader starting from the widget has no way to tell it is unreachable from the app itself.
- **Evidence:**
  ```dart
  // member_dashboard.dart:136-144 — what actually renders
  PrayerCheckCard(
    footer: hasCircle
        ? _GatheringLine(streak: streak, longest: longest)
        : null,
  ),
  ```
  `grep -rn MemberStreakCard lib/ test/` returns only its own declaration in `member_dashboard.dart` and the three golden-preview call sites in `test/design_preview_test.dart:716,718,720`.
- **Fix:** Delete `MemberStreakCard` from `member_dashboard.dart` and its golden cases in `design_preview_test.dart`, or state in a comment why the golden is kept for a component nothing renders. As written it is a maintained implementation with a load-bearing doc comment for a screen that no longer exists.
- **Confidence:** HIGH — confirmed by grep across `lib/` and `test/`.

## Coverage

Read in full (64 files, no `*.g.dart`):

- `lib/features/shared/`: `catalogue_screen.dart`, `leaderboard_reveal.dart`, `leaderboard_screen.dart`, `leaderboard_summary_sheet.dart`, `member_detail_screen.dart`, `more_scaffold.dart`, `my_budget_screen.dart`, `program_period_screen.dart`, `rename_pocket.dart`, `role_placeholder_screen.dart`, `role_shell.dart`, `search_screen.dart`, `tasks_screen.dart`, `wall_actions.dart`.
- `lib/features/nazim/`: `audit_log_screen.dart`, `budgets_screen.dart`, `circle_detail_screen.dart`, `circle_wall_view_screen.dart`, `circle_walls_screen.dart`, `flagged_expenses_screen.dart`, `nazim_bazm_screen.dart`, `nazim_circles_screen.dart`, `nazim_dashboard.dart`, `nazim_finance_screen.dart`, `nazim_library_screen.dart`, `nazim_members_screen.dart`, `nazim_more_screen.dart`, `nazim_programs_screen.dart`, `nazim_statements_screen.dart`, `nazim_wall_screen.dart`, `pocket_detail_screen.dart`, `role_assignment_screen.dart`, `roofka_detail_screen.dart`.
- `lib/features/member/`: `member_dashboard.dart`, `member_honours_screen.dart`, `member_more_screen.dart`, `member_profile_screen.dart`, `member_wall_screen.dart`.
- `lib/features/pocket/`: `attendance_screen.dart`, `pocket_dashboard.dart`, `pocket_expenses_screen.dart`, `pocket_members_screen.dart`, `pocket_more_screen.dart`, `pocket_programs_screen.dart`, `pocket_wall_screen.dart`.
- `lib/features/circle/`: `circle_dashboard.dart`, `circle_expense_form.dart`, `circle_join_requests_screen.dart`, `circle_members_screen.dart`, `circle_more_screen.dart`, `circle_programs_screen.dart`, `circle_promotion_requests_screen.dart`, `circle_wall_screen.dart`.
- `lib/features/auth/`: `login_screen.dart`, `onboarding/announcement_screen.dart`, `onboarding/find_circle_screen.dart`, `onboarding/hadith_screen.dart`, `onboarding/onboarding_state.dart`, `onboarding/register_account_screen.dart`, `onboarding/register_name_screen.dart`, `onboarding/welcome_screen.dart`.
- `lib/features/waiting/waiting_dashboard.dart`, `lib/features/splash/splash_screen.dart`, `lib/features/guest/guest_dashboard.dart`.

Cross-checked (not part of this area, read only to verify a claim made by a file above): `lib/widgets/app_bottom_nav.dart` (tab index tables), `lib/app/router.dart` (route guard, `_sharedPrefixes`, `dashboardFor`, `Routes.bazm`/`Routes.pocket` children), `lib/widgets/app_header.dart` (back-button logic), `test/app/navigation_targets_test.dart` (the tab-switcher guard test), `lib/providers/pocket_ic_provider.dart:105-130` (`myPocketWall`, to confirm it is properly scoped by `pocket_id` — it is), `lib/models/profile.dart` (`canManageCircleMembers`/`canManagePocketMembers`, both deliberately include the Nazim), `lib/features/bazm/add_pocket_member_screen.dart` (confirmed it has no `RoleShell`), and a `grep` across `lib/` and `test/` for `MemberStreakCard`.

Not opened: nothing in the assigned area was skipped. Files outside the assigned area (`lib/features/bazm/`, `lib/features/finance/`, `lib/features/rudad/`, `lib/features/utilities/`, `lib/providers/`, `lib/widgets/` beyond the specific cross-checks above) were not swept and may contain their own instances of the same defect classes found here (in particular, the `_attendanceRoot`-style role→route mismatch in FEAT-B-01 and the tab-switcher-evading-the-guard-test shape in FEAT-B-03 are worth checking for siblings in `lib/features/bazm/bazm_dashboard.dart`, which is out of this area's scope). `flutter analyze` was not run for this pass; findings rest on direct code reading and cross-file tracing only.


---

# FEAT-A — finance, rudad, library, bazm, utilities (17.4k lines)


Scanned: all 46 non-generated `.dart` files across `lib/features/finance/` (22
files), `lib/features/rudad/` (7), `lib/features/library/` (7),
`lib/features/bazm/` (6) and `lib/features/utilities/` (4) — every file in the
assignment, read in full (~17,400 lines). Cross-checked route wiring in
`lib/app/router.dart` for every `context.push`/`context.go` target found in
these files, and skimmed the relevant sections of `AUDIT.md`/`BUG.md` first to
avoid re-reporting closed items. No `*.g.dart` files exist under these
directories, so nothing was skipped there. Did not open `lib/providers/*`,
`lib/core/*`, `lib/models/*` or `lib/widgets/*` except where a one-line grep
was needed to confirm a route exists — those trees belong to other areas.

## Findings

### FEAT-A-01 · Editing a fractional-rupee entry silently rounds it away
- **Severity:** HIGH
- **Category:** CORRECTNESS
- **Where:** `lib/features/finance/fund_tab.dart:294-295`, `lib/features/finance/zaati_aanat_tab.dart:384-387`, `lib/features/finance/aanat_tab.dart:473-476`, `lib/features/finance/expense_form_sheet.dart:142-143` and `:568-569`
- **What goes wrong:** Every money-entry sheet in Finance that pre-fills an existing amount for editing does it with `.toStringAsFixed(0)`, which truncates to whole rupees. All five amount fields accept decimals (`TextInputType.numberWithOptions(decimal: true)` with a validator that only checks `n >= 0` / `n > 0`, never integer-ness), so a real entry can genuinely hold paisa (e.g. an Aanat gift of 1500.50, or a split expense line). Reopening that entry to correct an unrelated field (a date, a note, another split line) shows the amount as "1501" or "1500" instead of "1500.50" — and if the person does not notice and re-types the exact figure, pressing Save writes the rounded value back, permanently losing the fraction. This hits: correcting an Aanat entry (`aanat_tab.dart`, which the file's own comment calls "an upsert… a second entry is a correction"), correcting a Zaati Aanat cell, editing a Fund entry, and editing any expense or one of its split lines.
- **Evidence:**
  ```dart
  // fund_tab.dart:294-295
  late final _amount = TextEditingController(
      text: widget.existing?.amount.toStringAsFixed(0) ?? '');
  // aanat_tab.dart:473-476
  late final _amount = TextEditingController(
      text: widget.initialAmount == null || widget.initialAmount == 0
          ? ''
          : widget.initialAmount!.toStringAsFixed(0));
  // expense_form_sheet.dart:142-143
  late final _amount = TextEditingController(
      text: widget.existing?.amount.toStringAsFixed(0) ?? '');
  ```
- **Fix:** Seed every one of these controllers from the same helper the rest of the app already has for money (`amountOnly`/`pkr` strip formatting, or a plain `amount.toString()` when the value is whole) so the field shows the exact stored figure, not a rounded one. Since this is the same mistake copied five times, put the fix in one shared helper (e.g. `moneyFieldText(double? v)`) that both `expense_form_sheet.dart` and the three Collection tabs call, rather than patching each site separately.
- **Confidence:** HIGH — the truncation is unconditional in all five call sites and the validators explicitly allow decimals; the only judgment call is how often a fractional rupee amount actually gets typed in practice.

### FEAT-A-02 · The one gate between a pocket and Finance shows amounts with no formatting
- **Severity:** MEDIUM
- **Category:** CORRECTNESS
- **Where:** `lib/features/bazm/bazm_expense_review.dart:71,127,177` and `lib/features/bazm/bazm_pocket_detail.dart:511`
- **What goes wrong:** `bazm_expense_review.dart`'s own docstring says "This screen is the ONLY gate between a pocket and Finance" — it is where a Bazm In-Charge reads an amount and decides whether to send it on. Every other money screen in the app (Finance's collection tabs, statement, budgets, expenses, etc.) renders amounts through `pkr()`/`amountOnly()`, which adds the currency label and thousands separators. This screen and the pocket-detail expense tab instead call `.toStringAsFixed(2)` / `.toStringAsFixed(0)` directly on the raw double, so a review card shows "150000.00" or a section header shows "3 awaiting  ·  150000" instead of "PKR 150,000" — no grouping, easy to misread by an order of magnitude on the one screen whose whole job is approving a figure before it becomes irreversible ("Finance will see it immediately, and the Pocket In-Charge will no longer be able to edit it.").
- **Evidence:**
  ```dart
  // bazm_expense_review.dart:71
  title: '${pending.length} awaiting  ·  ${total.toStringAsFixed(0)}',
  // bazm_expense_review.dart:127
  Text(e.amount.toStringAsFixed(2), ...)
  // bazm_pocket_detail.dart:511
  trailingText: e.amount.toStringAsFixed(0),
  ```
- **Fix:** Replace all three call sites with `pkr(...)` (or `amountOnly(...)` where a bare figure without the currency label is wanted), matching every sibling money screen.
- **Confidence:** HIGH that the inconsistency exists; MEDIUM on severity, since no figure is computed wrong — it is a formatting gap on a screen where a misread amount has real consequences (irreversible submission to Finance) rather than a certain factual error.

## Coverage

Read in full: `money_write_guard.dart`, `collection_csv.dart`, `collection_screen.dart`, `finance_budgets_screen.dart`, `muawein_history_screen.dart`, `year_strip.dart`, `month_close_screen.dart`, `finance_charts_screen.dart`, `finance_more_screen.dart`, `finance_statement_screen.dart`, `markaz_screen.dart`, `manage_collection_people.dart`, `expense_detail_screen.dart`, `fund_tab.dart`, `zaati_aanat_tab.dart`, `aanat_tab.dart`, `special_causes_tab.dart`, `expense_form_sheet.dart`, `finance_breakdown_screen.dart`, `zakat_screen.dart`, `finance_dashboard.dart`, `finance_expenses_screen.dart` (all of `lib/features/finance/`); `rudad_screen.dart`, `rudad_field.dart`, `rudad_canvas_screen.dart`, `rudad_canvas.dart`, `nazim_rudad_screen.dart`, `nazim_rudad_viewer.dart`, `rudad_calibration_screen.dart` (all of `lib/features/rudad/`); `library_more_screen.dart`, `book_requests_screen.dart`, `library_dashboard.dart`, `stock_screen.dart`, `book_detail_screen.dart`, `loans_screen.dart`, `books_screen.dart` (all of `lib/features/library/`); `bazm_expense_review.dart`, `bazm_dashboard.dart`, `bazm_pockets_screen.dart`, `bazm_more_screen.dart`, `bazm_pocket_detail.dart`, `add_pocket_member_screen.dart` (all of `lib/features/bazm/`); `utilities_screen.dart`, `islamic_date_screen.dart`, `qibla_screen.dart`, `prayer_times_screen.dart` (all of `lib/features/utilities/`).

Not opened: anything outside the five assigned directories (providers, core, models, widgets, other feature areas) — those belong to sibling audit areas. Grepped (not fully read) `lib/app/router.dart` only to confirm that every `context.push`/`context.go` target referenced from these 46 files resolves to a real route; all of them do, including `${Routes.finance}/close` (reached only via the Finance dashboard's "Needs you" attention item when `preCloseChecksProvider.canClose` is true, not from a permanent button — this reads as deliberate, matching the file's own "control surface, exception list" design rather than a missed link, so it is not reported as DEAD).

Two things noticed but deliberately not reported as findings: `rudad_calibration_screen.dart`'s route was removed from the nav on 2026-09-04 per its own file-header comment (intentional, with a documented recovery path — matches the existing memory note, not new); and `AdhanAlarm.isSupported` gating the adhan switches to Android only in `prayer_times_screen.dart` is the documented-correct behaviour per the task brief, not a bug.


---

# HYG — repo hygiene (proposals only, nothing deleted)


Scanned: repo-root doc files (AUDIT.md, BUG.md, LOGS.md, SUGGESTIONS.md,
SUGGESTIONS_AUDIT.md, README.md, muqaddim.iml, firebase.json, dart_test.yaml),
`design_refs/`, `muqaddim_spec_documents/`, `_preview/`, `100_hadith_catagorized/`,
`docs/`, `.superpowers/`, `rudad_templates/`, and every file under `assets/`,
cross-checked against `lib/`, `test/`, `pubspec.yaml`, `AUDIT.md`/`BUG.md`, and
the Obsidian vault at `01 - PROJECTS/Muqaddim`. Every candidate was grepped
across the whole repo (not just `lib/`) before judgement, `git ls-files`
checked for tracking, and the vault searched by filename/topic for an existing
equivalent. Skipped: `supabase/*.sql` migration content, `android/`/`ios/`
platform boilerplate, and the large in-flight uncommitted leaderboard feature
(dozens of `??`/`M` files in `git status`) — none of that is what this pass
was asked to look at, and touching it would be scope creep into a feature
that's mid-flight, not clutter.

## Findings

### HYG-01 · `design_refs/` — design source images, not shipped, not in vault
- **Recommendation:** MOVE TO VAULT (with a coordinated reference fix — this is not a plain move)
- **What it is:** 18 files, 8.5 MB, git-tracked. 12 JPGs (`dark mode.jpg`,
  `dark_modev2.jpg`, `light mode.jpg`, `design_ref_01/02/03/06/07/08/09/10/11.jpg`
  — note `04` and `05` were never present) plus a `vecteezy_source/` subfolder
  (2 license PDFs, 2 `.eps`, 2 `.jpg` — the Islamic pattern/icon stock source
  files) not mentioned in the original known-case description but tracked
  alongside the rest.
- **References:** NOT in `pubspec.yaml` assets (confirmed — only
  `assets/lottie/`, `assets/images/`, `assets/illustrations/`,
  `assets/content/`, `assets/rudad/` are declared), so nothing is shipped in
  the app. Referenced from three Dart **comments** (not asset loads):
  `lib/app/theme.dart:95`, `lib/widgets/cockpit_grid.dart:87`,
  `test/theme_test.dart:31`. Referenced from **five** spec docs (the known
  case said four; a fifth exists):
  `muqaddim_spec_documents/BUILD_00_FOUNDATION.md`,
  `BUILD_04_SHARED_WIDGETS.md`, `BUILD_05_AUTH.md`, `BUILD_06_NAZIM.md`, and
  `BUILD_14_UTILITIES.md`. `BUILD_00_FOUNDATION.md:307` even documents it in
  the folder tree as `design_refs/  # Visual reference images (not shipped in
  app)` — the spec itself already says this doesn't belong in the shipping
  tree.
- **Vault equivalent:** none. Searched `01 - PROJECTS/Muqaddim` for
  `*design*` — only `ARCHITECTURE.md`, `CLAUDE.md`, `DECISIONS.md` etc. match,
  no image folder.
- **What a clean move requires (worked out, not just asserted):**
  1. Copy all 18 files into the vault, e.g.
     `01 - PROJECTS/Muqaddim/design_refs/`, preserving the `vecteezy_source/`
     subfolder.
  2. Move `muqaddim_spec_documents/` (HYG-02) into the vault **at the same
     time** and at a location where its existing relative mentions of
     `design_refs/` keep resolving conceptually — since both are moving
     together, the five spec-doc references don't need edits, only the
     README-visible location changes.
  3. Rewrite the three **code-comment** pointers, since code is staying in
     the repo while the file it cites is leaving: `theme.dart:95`,
     `cockpit_grid.dart:87`, `theme_test.dart:31` should say the image now
     lives in the vault (or drop the path and keep only the palette-name
     description) rather than pointing at a directory that no longer exists
     in the repo — left as-is, a future reader who tries `cat
     design_refs/dark_modev2.jpg` after the move hits a dangling reference,
     which is exactly the "comment says something the repo can't back up"
     failure mode this audit is watching for.
  4. `git rm -r design_refs` — nothing in `pubspec.yaml` or `lib/` reads the
     files at runtime, so this is safe for the build; confirmed no
     `Image.asset('design_refs/...')` or `File('design_refs/...')` exists
     anywhere.
  5. No test depends on the files existing — `theme_test.dart:31`'s
     reference is inside a comment, not a file read.
- **Confidence:** HIGH.

### HYG-02 · `muqaddim_spec_documents/` — the original greenfield build spec, superseded
- **Recommendation:** MOVE TO VAULT
- **What it is:** 20 files, 280 KB, git-tracked. `CLAUDE.md` plus
  `BUILD_00`…`BUILD_18` (skipping some numbers), `06_SCREENS_FINANCE.md`, and
  `11_RUDAD (1).md`. This is the pre-build specification the app was written
  from.
- **References:** Not referenced from any file under `lib/` or `test/`
  (grepped both, zero hits). One live cross-reference **within the docs
  themselves**: `BUG.md:5` points at
  `muqaddim_spec_documents/BUILD_18_DEVICE_TEST_FINDINGS.md` for detail on its
  own tracked items — so BUG.md (HYG-04, also proposed for the vault) and this
  directory should move together to keep that link resolvable.
- **Vault equivalent:** Partial and superseding, not absent. The vault
  already has `CLAUDE.md` (`status: active`, `updated: 2026-09-02`) as the
  living context map, and `ARCHITECTURE.md` as the living architecture doc.
  `muqaddim_spec_documents/CLAUDE.md` opens with **"Status: Greenfield —
  nothing built yet"** — stale by the project's own memory note (the schema
  is migrated, not greenfield) and directly contradicted by the vault's own
  `CLAUDE.md`. This is historical value (the original plan, useful for "why
  did we build it this way"), not current guidance, which is exactly the
  vault's job per the Obsidian-App README pattern ("purpose, architecture,
  decisions... the engineering story").
- **Reasoning:** This is markdown, zero code, describing intent and a build
  order that has already happened. It belongs in the vault as historical
  record, ideally under a subfolder (e.g. `01 - PROJECTS/Muqaddim/spec/`) so
  it doesn't get confused with the vault's current, active `CLAUDE.md`.
- **Confidence:** HIGH.

### HYG-03 · `_preview/` — a leftover Node/sharp image-conversion workspace, duplicated content, zero references
- **Recommendation:** DELETE
- **What it is:** 16 files, 4.8 MB, git-tracked: 11 `design_ref_NN.png` (PNG
  re-encodes of the `design_refs/` JPGs), `circle_template.png`,
  `pocket_front.png`, `pocket_back.png`, plus `package.json` /
  `package-lock.json` declaring a single dependency, `sharp` (a Node image
  library) — i.e. this is a local image-conversion tool workspace, not an
  app asset folder.
- **References:** Zero. Grepped `lib/`, `test/`, `pubspec.yaml`, and every
  root `.md` for `_preview/` (excluding the unrelated `design_preview_test.dart`
  test filename, which matches the substring `_preview` but is a different
  thing entirely — a Flutter golden test, at `test/design_preview_test.dart`,
  whose generated output goes to the gitignored `/test/preview/`, also
  unrelated). Nothing anywhere invokes `_preview/package.json`'s scripts or
  reads its images.
- **Verified duplication:** `_preview/pocket_back.png` (126,834 bytes) and
  `_preview/pocket_front.png` (382,109 bytes) are byte-size-identical to
  `rudad_templates/خاکہ بزم ساتھی(back).png` and `...(front).png`.
  `_preview/circle_template.png` (227,726 bytes) matches
  `rudad_templates/سرکل کا خاکہ(full).png` exactly. This folder is a
  scratch conversion output of files that already exist elsewhere in the repo
  (and are themselves proposed for the vault — HYG-06).
- **Vault equivalent:** N/A — this is a disposable tool workspace, not
  documentation or design reference; nothing to preserve.
- **Confidence:** HIGH.

### HYG-04 · `AUDIT.md`, `BUG.md`, `LOGS.md`, `SUGGESTIONS.md`, `SUGGESTIONS_AUDIT.md` — engineering narrative living in the repo
- **Recommendation:** MOVE TO VAULT
- **What it is:** Five root-level markdown files, git-tracked, ~336 KB total
  (`AUDIT.md` 128 KB / 2365 lines, `BUG.md` 96 KB, `LOGS.md` 36 KB,
  `SUGGESTIONS.md` 48 KB, `SUGGESTIONS_AUDIT.md` 28 KB). Pure prose: a
  forensic code audit, a bug tracker with owner-only `[D]` sign-off states, a
  session-state log, and a structural-improvement plan plus its own audit.
- **References:** No code references any of them. `BUG.md:5` references
  `muqaddim_spec_documents/BUILD_18...` (see HYG-02). They cross-reference
  each other by name in prose only.
- **Vault equivalent:** The vault already runs the same job, in the same
  shape, dated the same week: `JOURNAL.md` ("Newest first. What happened,
  why, what was tried, what it cost to find out"), `DECISIONS.md`,
  `PROBLEMS.md`, `ARCHITECTURE.md`, all `updated: 2026-09-02`. `JOURNAL.md`'s
  2026-09-02 entry ("The audit backlog was measured, and two live bugs fell
  out... A25 was half done...") is visibly the narrative write-up of the same
  finding `BUG.md` tracks as a checklist item. **This is not a case of "no
  vault equivalent exists"** — the owner has already started running the
  vault-side process in parallel; the repo files are the raw working
  documents that fed it.
- **Reasoning / caution:** `BUG.md` is not purely historical — its own header
  says status codes are "owner only," implying it's still an active
  worklist, not a closed record. A move must **preserve it as its own vault
  file** (e.g. alongside `PROBLEMS.md`, not merged into `JOURNAL.md`, which
  is prose-only and doesn't carry a checklist) so the owner doesn't lose the
  itemised tracker mid-use. `README.md` is unaffected either way (see HYG-05).
- **Confidence:** MEDIUM — HIGH that these belong in the vault by the stated
  philosophy; MEDIUM on timing, since `BUG.md` reads as still in active use
  and moving it needs the owner to confirm work-in-progress items are
  captured first.

### HYG-05 · `README.md` — never customised from the `flutter create` template
- **Recommendation:** KEEP (repo is the right place for a README; content is stale, not the location)
- **What it is:** 647 bytes, git-tracked, the stock "A new Flutter project"
  boilerplate `flutter create` generates, unedited.
- **References:** N/A — a README isn't referenced, it's read by humans.
- **Vault equivalent:** N/A — a README belongs in the repo by convention (the
  landing point for anyone who clones it); this isn't a hygiene violation of
  location, just of content.
- **Reasoning:** Not a MOVE/DELETE candidate — flagged only because the repo
  ships zero setup instructions (Supabase env vars, how to run `flutter test
  --tags integration`, etc. — all of which currently only exist in
  `dart_test.yaml`'s comments and the vault). Out of scope to rewrite here;
  noted for the owner.
- **Confidence:** HIGH.

### HYG-06 · `rudad_templates/` — original Urdu-named design source, never shipped
- **Recommendation:** MOVE TO VAULT
- **What it is:** 3 PNGs, 728 KB, git-tracked, Urdu filenames (`خاکہ بزم
  ساتھی(back).png`, `...(front).png`, `سرکل کا خاکہ(full).png`) — the raw
  source templates the shipped `assets/rudad/circle_rudad.jpeg` and
  `pocket_rudad.jpeg` were derived from (matching byte sizes to `_preview/`'s
  copies, see HYG-03).
- **References:** Zero. Grepped the whole repo (excluding `node_modules`,
  `build`, `.git`) for `rudad_templates` — no hits in `lib/`, `test/`,
  `pubspec.yaml`, or any doc. The actually-shipped files are
  `assets/rudad/circle_rudad.jpeg` and `assets/rudad/pocket_rudad.jpeg`,
  referenced from `lib/features/rudad/rudad_field.dart:154,568` — those stay
  in the repo; this is the pre-conversion source only.
- **Vault equivalent:** None found (searched `01 - PROJECTS/Muqaddim` for
  `*rudad*` / `*template*` — no match).
- **Reasoning:** Design source material for a shipped asset is exactly what
  the vault's "design reasoning" bucket is for — the repo should hold the
  jpeg the app actually draws over, not the Urdu-named originals nobody's
  code touches.
- **Confidence:** HIGH.

### HYG-07 · `100_hadith_catagorized/100_hadiths_finance_neutral_general.json` — byte-identical duplicate of a shipped asset
- **Recommendation:** DELETE
- **What it is:** 1 file, 1413 lines, git-tracked.
- **References:** Zero from code. `diff -q` against
  `assets/content/hadiths.json` (the file actually declared in `pubspec.yaml`
  under `assets/content/` and referenced from
  `lib/widgets/daily_hadith_card.dart` and `test/widgets/hadith_pick_test.dart`)
  returns **identical** — same title, same counts, same content, to the byte.
- **Vault equivalent:** N/A — this isn't documentation or design reasoning,
  it's a duplicate data file. Nothing worth preserving that `assets/content/hadiths.json`
  doesn't already carry, and that file stays in the repo since it ships.
- **Reasoning:** A stray copy of a shipped asset left at the repo root from
  whatever session first authored it. Deleting it loses nothing — the real
  copy is tracked, in the right place, and in use.
- **Confidence:** HIGH.

### HYG-08 · `docs/superpowers/` — in-flight feature working docs, untracked
- **Recommendation:** MOVE TO VAULT (once the feature lands) — currently KEEP as-is, no urgent action
- **What it is:** 2 files, 72 KB, **not git-tracked** (`git status` shows
  `?? docs/`) — a plan and a spec for the leaderboards engine currently being
  built (matches the large in-progress `??`/`M` leaderboard changes visible
  in `git status`).
- **References:** Not referenced from `lib/`/`test/`/`pubspec.yaml` — these
  are planning docs, not code.
- **Vault equivalent:** None yet, but the vault's own `JOURNAL.md` already
  has a 2026-09-02 entry describing this same leaderboards work landing, so
  the pattern of "this kind of thing goes in the vault" is already
  established.
- **Reasoning:** Because it's untracked and the feature is mid-flight (dozens
  of related modified/new files per `git status`), moving it now risks
  deleting the working plan out from under an active build. Once the
  leaderboards branch lands, this should follow `muqaddim_spec_documents`'s
  pattern into the vault rather than staying as an untracked root folder
  indefinitely.
- **Confidence:** MEDIUM — the recommendation is time-boxed rather than
  immediate, so it's more of a "don't forget" than a "do now."

### HYG-09 · `.superpowers/sdd/` — self-gitignored SDD scratch directory
- **Recommendation:** KEEP (no action — already excluded from git by its own nested `.gitignore`)
- **What it is:** ~30 files, 1.1 MB on disk, but `.superpowers/sdd/.gitignore`
  contains a bare `*`, so every file under it (patches, snapshots, per-task
  reports for the same leaderboards-engine work as HYG-08) is already
  ignored. `git status --porcelain -uall .superpowers` returns nothing.
- **References:** N/A — self-managed scratch space for the `superpowers`
  skill's structured-development workflow, not part of the shipped repo.
- **Vault equivalent:** N/A.
- **Reasoning:** This is exactly what a `.gitignore`'d scratch directory
  should look like — it costs disk space locally but never enters git
  history or a clone. Not a finding against the repo; included here only
  because the dispatch named it explicitly. No action needed.
- **Confidence:** HIGH.

### HYG-10 · `muqaddim.iml` — IntelliJ project file, tracked despite its own `.gitignore` rule excluding it
- **Recommendation:** DELETE (from git tracking; IDE regenerates it locally)
- **What it is:** 859 bytes, git-tracked.
- **References:** N/A — IDE metadata, not read by the app or its tooling.
- **Contradiction found:** `.gitignore`'s "IntelliJ related" section lists
  `*.iml` explicitly, yet `git ls-files muqaddim.iml` shows it tracked — it
  must have been committed before that gitignore rule existed (or added with
  `-f`), and the rule has been silently failing to do its job ever since.
- **Vault equivalent:** N/A — this is disposable per-machine IDE config, not
  documentation.
- **Reasoning:** Auto-regenerated by Android Studio/IntelliJ on open; keeping
  it in git means every contributor's IDE churn (or absence of the file)
  shows as a diff. `git rm --cached muqaddim.iml` and the existing
  `.gitignore` rule then does its job.
- **Confidence:** HIGH.

### HYG-11 · `firebase.json`, `lib/firebase_options.dart`, `android/app/google-services.json` — real, wired, NOT clutter (contradicts stale memory note)
- **Recommendation:** KEEP
- **What it is:** Firebase config, git-tracked (`firebase.json`) or
  newly-added untracked (`google-services.json`, `firebase_options.dart`,
  `GoogleService-Info.plist` — all appear as `??` in `git status`, added
  2026-09-05, today).
- **References:** `lib/core/push_service.dart` (new file, dated in its own
  doc comment "Audited 2026-09-05") imports `firebase_core` and
  `firebase_messaging`, is called from `lib/main.dart:92`
  (`PushService.init()`), `lib/app/app.dart:49,72`
  (`PushService.registerForCurrentUser()`), and
  `lib/core/session_service.dart:71` (`PushService.unregister()`). This is
  live, wired push-notification code, not a leftover.
- **Reasoning:** Flagged explicitly because the project's own standing memory
  note says "No Firebase in Muqaddim — push is Supabase Realtime; the BUILD
  docs are stale and still say Firebase." That note is itself now stale as of
  today's commit: Firebase push was added deliberately alongside Supabase
  Realtime (the code's own comment explains why — Realtime badges die when
  the app is killed, so FCM covers "something happened elsewhere" while
  Supabase Realtime covers in-app live updates). This is not a hygiene
  finding against the repo; it's a note that the memory file needs updating,
  which is outside this audit's remit to fix but worth surfacing since the
  dispatch listed `firebase.json` as a candidate.
- **Confidence:** HIGH.

### HYG-12 · `assets/illustrations/laurel.svg` — dead, explicitly superseded by its own neighbour
- **Recommendation:** DELETE
- **What it is:** 2019 bytes, **untracked** (`git status` shows `??` — added
  2026-09-04, never committed).
- **References:** Zero in `lib/` or `test/` (no dynamic path construction
  found either — checked for string interpolation into
  `assets/illustrations/`). `lib/features/shared/leaderboard_screen.dart:1132`
  says outright: *"`assets/lottie/laurels.json` replaced the flat SVG"* — the
  code's own comment documents that this exact file was superseded.
- **Vault equivalent:** N/A — not documentation.
- **Reasoning:** Added and superseded within the same uncommitted batch of
  work (both `laurel.svg` and `laurels.json` are `??` in `git status`, added
  within a day of each other). Since it was never committed, deleting it
  costs nothing and removes a file that would otherwise ship as unreferenced
  dead weight the moment this branch is committed.
- **Confidence:** HIGH.

### HYG-13 · `assets/lottie/loading.json` — bundled, wired nowhere, a spinner the app never uses
- **Recommendation:** REDUNDANT — wire it up rather than delete
- **What it is:** 22,254 bytes, git-tracked (added 2026-08-29, well before
  the current uncommitted batch).
- **References:** Zero in `lib/` or `test/` — every other file in
  `assets/lottie/` has at least one call site (checked all 12); this one has
  none. No shared `LoadingIndicator`-style widget exists in `lib/widgets/` to
  wire it into (searched `lib -iname "*loading*"` — nothing).
- **What using it would take:** The app currently falls back to a plain
  `CircularProgressIndicator` at 13 call sites across `lib/` (e.g.
  `lib/widgets/csv_export_button.dart`, `primary_button.dart`,
  `progress_card.dart`), a generic Material spinner with no brand identity,
  while a branded Lottie loading animation sits bundled and unused. Wiring it
  up: add a small `LoadingIndicator` widget (same pattern as
  `lib/widgets/success_animation.dart`'s enum-based wrapper around a named
  Lottie asset) that renders `assets/lottie/loading.json`, and swap the
  highest-visibility `CircularProgressIndicator` call sites to use it.
- **Vault equivalent:** N/A.
- **Reasoning:** This is a capability someone already paid for (designed,
  exported, bundled, declared in `pubspec.yaml` via the blanket
  `assets/lottie/` directory entry) and then never connected — the textbook
  `REDUNDANT` case the brief calls out, distinct from `DEAD` because the
  fix is "use it," not "remove it."
- **Confidence:** MEDIUM — HIGH that it's unused; MEDIUM that wiring it in is
  the right call rather than the owner having deliberately decided against a
  branded spinner (no comment either way was found).

## Coverage

Read in full: `AUDIT.md` (head/structure), `BUG.md` (head/structure),
`LOGS.md`/`SUGGESTIONS.md`/`SUGGESTIONS_AUDIT.md` (heads), `README.md`,
`muqaddim.iml`, `firebase.json`, `dart_test.yaml`, `.gitignore`,
`lib/core/push_service.dart` (full), `lib/app/theme.dart` (excerpt around the
`design_refs` comment), `lib/widgets/cockpit_grid.dart` (excerpt),
`muqaddim_spec_documents/CLAUDE.md` (head), vault `README.md` (Obsidian App,
in full, per instructions), vault `CLAUDE.md`/`ARCHITECTURE.md`/`JOURNAL.md`/
`DECISIONS.md`/`PROBLEMS.md` (heads/excerpts).

Verified by content diff or byte-size match rather than by name alone:
`100_hadith_catagorized/...json` vs `assets/content/hadiths.json` (`diff -q`,
identical); `_preview/pocket_*.png` and `circle_template.png` vs
`rudad_templates/*.png` (byte-size match).

Grepped whole-repo (excluding `node_modules`, `build`, `.git`) for every
candidate's reference footprint before judging: `design_refs`,
`muqaddim_spec_documents`, `_preview`, `rudad_templates`, `100_hadith`,
`firebase`, each of the 12 `assets/lottie/*.json` and 11
`assets/illustrations/*.svg` files by name, and `logo.png`.

Did not open: the body text of `AUDIT.md`/`BUG.md`/`LOGS.md`/`SUGGESTIONS*.md`
beyond their headers/structure (they're each tens of KB of prose already
partially quoted in the vault's `JOURNAL.md`; the recommendation rests on
what kind of document they are and where their vault counterparts already
live, not on auditing their line-by-line content, which is BUG.md's own job,
not this pass's). Did not open `supabase/116_wipe_the_dummy_data.sql`,
`empty_storage_buckets.mjs`, or `promote_to_nazim.sql` beyond their headers —
these are untracked but well-documented "TOOL, NOT A MIGRATION" scripts
matching the pattern of already-tracked siblings (`diagnose_wall.sql`,
`seed_library_demo.sql`); they read as legitimate ops tools awaiting a
`git add`, not clutter, and weren't in the dispatch's named scope. Did not
open `vecteezy_source/`'s `.eps` files (binary, not meaningfully invertible
by grep) — their presence/size was confirmed via `git ls-files` only. Did not
examine the ~80 modified/untracked leaderboard-feature files in
`git status` — explicitly out of scope, a feature mid-flight, not clutter.
