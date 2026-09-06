# Leaderboards — design

Date: 2026-09-03
Status: approved design, not implemented

Three ranked boards — members, circles, pockets — revealed on a 10-day
cadence, reset yearly, with a champion title at year end.

---

## 1. Why this exists

A member-facing circle leaderboard already ships (`member_honours_screen.dart`,
`circle_leaderboard()` in `99d_member_gamification.sql`). It ranks the people in
your own circle on streak.

What does not exist is any board **above** the individual:

- the Nazim, and every member, has no way to see how circles compare
- a Circle In-Charge has no surface that reflects his own performance
- the pocket side has nothing at all
- nothing resets, so nothing is ever won

---

## 2. Decisions

Each of these was chosen by the owner during design. The rationale is recorded
because the cheap-looking alternative is wrong in a way that is not obvious
later.

### D-1 · Rule 21 stands. No points are displayed anywhere.

`CLAUDE.md` rule 21: *"Necki points are always private. Never display publicly.
Leaderboard shows rank and streak only."*

Enforced today in the return type of `circle_leaderboard()`, in
`org_members_view`, and by two passing tests (`permissions_test.dart:148`,
`leaderboard_test.dart:8`).

**No points system is built.** `necki_points` stays the dead, private,
never-written column it already is — grep confirms nothing in the codebase
increments it, so it has been 0 for every member since the schema was created.

Rows show rank, avatar, name. Members additionally show their streak, which
rule 21 explicitly permits. Circle and pocket rows show a consistency
indicator in the same slot.

### D-2 · Score = (attendances ÷ effective members + programs held) × consistency

Per-member base, not raw. With a raw base a 30-member half-present circle beats
a 2-member perfect one 42 to 9 and the small circle can never win — which
contradicts the requirement that a small consistent circle stays in contention.
Per-member, the same fixture is 6.00 to 3.33, and the large circle has a clear
route back: get the other members turning up.

The base is scale-invariant when consistency is equal — a 1-member and a
30-member circle with identical attendance rates score identically. Size stops
being a score and becomes a neutral fact, which is the intent.

Both levers stay live. A recruit who attends raises the per-member figure; a
name on the roster who never attends now costs the In-Charge.

**All three components are year-to-date.** Attendances, programmes held and
consistency are counted across the whole year so far, not the last 10 days.
The 10-day cadence governs when standings are *published* (D-4), never what
they are computed from. Old data is kept and keeps counting; each reveal is the
full year re-ranked with everything accumulated since the last one.

### D-2a · "Effective members" is pro-rata, and that is what stops the gaming

The divisor is not a headcount. Each member contributes the **share of the
year's programmes that fell inside their own active span**: someone on the
roster all year counts 1.0, someone deactivated after 8 of 10 programmes counts
0.8, and their attendances over those 8 still count in the numerator.

A plain headcount would have made the divisor the obvious lever — deactivate
your least active members and the score rises. Pro-rata removes that: a
deactivation stops future damage, which is honest because the person really has
left, but it cannot erase the opportunities they already missed. There is
nothing to gain by deactivating someone who is genuinely still attending.

This is why deactivation is described as not affecting the ranking. It cannot
be literally true in both directions — a member kept in a fixed divisor drags
the score down forever, and one removed from it raises the score on the spot.
Pro-rata is the shape where deactivating moves the number by nothing.

**A Circle In-Charge may only deactivate.** Deleting a member is a request to
the Nazim, not an action. That is the second half of the same guard: the only
operation that can shrink a divisor retroactively requires approval from
someone who is not being ranked by it. No such request flow exists yet —
`circle_join_requests` and `pocket_to_circle_requests` are the patterns to
follow, and building it is part of this work.

### D-3 · Consistency = share of span-overlap members with streak >= 3

Bounded 0–1, so it can never inflate the product.

**The population is span-overlap, not `is_active`.** A member counts if their
active span overlaps the scoring year — the same population D-2a's `eff`
already reasons about — not whether they happen to be active right now.
`is_active` was rejected because it reopens exactly the hole D-2a closes:
gated on current membership, deactivating your least consistent member would
raise the multiplier on the spot, the one-click score lever the pro-rata
divisor was built to remove, coming back through the consistency term
instead. Span-overlap has no such lever — someone deactivated today still
counts for the rest of this year — while an all-time population (never
shedding anyone) was rejected too, for the opposite reason: `circle_id`
survives departure, so a member who left years ago would hold their frozen
streak against the circle forever.

`streak >= 3` is not a new constant. It is the existing `streak_3` /
*Three in a Row* achievement threshold seeded in `99d_member_gamification.sql`
— the organisation already treats three in a row as meaningful.

Read straight off `member_engagement.streak`, which the attendance trigger
already maintains, including the 14-day grace that pauses rather than breaks a
streak when no programme was held.

Deliberately **not** average attendance rate — that is
`attendances ÷ (members × programs)`, which puts attendances on both sides of
the formula and lets one good turnout count twice.

### D-4 · The dam: standings are sealed, data is not

Scores accumulate continuously. Standings are published every 10 days.

Every board reads **the last published snapshot, never the live score**. If the
client could compute the live standing, the seal would be a UI lie anyone could
see through. It also makes reads cheap — one small pre-ranked table instead of
aggregating attendance on every screen open.

10 days is not arbitrary: `acknowledge_yearly_rudad()` already uses
`NOW() + INTERVAL '10 days'`. The cadence matches the app's existing tempo.

### D-5 · The year is the unit; the champion is a title

`rudad_reports` is keyed on `(type, scope, month, year)`, a yearly report is
`month = 0`, and once the Nazim acknowledges a year the monthlies are swept
leaving only the yearly. Active data really is one calendar year.

So the board resets annually. Snapshots carry a `year`; a new year starts
empty. Old snapshots are kept — they are small, and they are the record of how
the year went.

At year end the winning circle's In-Charge is conferred a champion title
through the existing `ceremonial_titles` / `member_title_assignments`
machinery, reusing `titles_provider.dart` and the titles UI already built.

### D-6 · The Bazm In-Charge gets a trend, not a rank

`is_bazm_incharge()` is an unscoped boolean — one office over all pockets. A
leaderboard of one is not a leaderboard.

His programmes are held for all pockets at once, so they count into **every**
pocket's score: a common exam every pocket sits on the same day, where
differences in turnout are real differences rather than artefacts of one
In-Charge scheduling more conveniently than another. His effort lifts the whole
field, and slack from him shows as the entire pocket board going quiet.

His own surface shows this period against his last — programmes held, share of
pockets that turned up. He competes against himself, the only honest contest
available when you are the only player.

---

## 3. Data model

Two new tables, and one new column on two existing ones. (One existing
function is widened too — see the avatar note in §4.)

### `deactivated_at` — D-2a does not work without it

Pro-rata needs each member's active span, and **the schema cannot express one
today**: `profiles` and `org_members` carry `is_active` as a bare boolean and
nothing that says when it changed. `updated_at` moves on every edit — a phone
number correction would look like a deactivation — so it cannot stand in.

    ALTER TABLE profiles    ADD COLUMN deactivated_at TIMESTAMPTZ;
    ALTER TABLE org_members ADD COLUMN deactivated_at TIMESTAMPTZ;

A member's span is `[created_at, COALESCE(deactivated_at, now())]`, and
`set_profile_active()` maintains the column: set it on deactivate, null it on
reactivate.

Backfill for rows already inactive when the column arrives: `updated_at`, as
the best available approximation, with the imprecision accepted rather than
hidden. Cheap to get right here — the database currently holds 2 profiles.

```
leaderboard_seasons
  id, year, period_index, opens_on, closed_at

leaderboard_standings
  id, season_id, board ('member' | 'circle' | 'pocket'),
  scope_id, entity_id, rank_position, prev_rank_position,
  consistency, is_ranked
```

**`rank_position`, never `position`.** Patch 107 exists because the deployed
`circle_leaderboard()` was renamed to `rank_position` in the dashboard — the
SQL files still said `position`, `member_provider.dart` read `json['position']`
and got null, and `?? 0` turned it into a zero, so every row on the member
leaderboard ranked 0 silently. `position` is a reserved word and a built-in
Postgres function. The deployed convention is `rank_position` and this feature
follows it.

`scope_id` is what the board is ranked *within*: the circle id on a member
board, and NULL on the circle and pocket boards, which are org-wide. It is what
lets one table hold every board without a separate table per level.

`prev_rank_position` is stored, not derived — the climb animation needs to know
where a row came from, and recomputing it from the previous snapshot at read
time is a join the client should not have to pay for.

### Period boundaries are deterministic

A period is a 10-day block counted from the start of the calendar year:
`period_index = floor(day_of_year / 10)`.

This matters beyond tidiness. Because boundaries are computable without a
server call, the client can render "next ranking in X days" offline and
schedule the T-1 local notification on device — the same way prayer times are
computed on-device with no network.

### Snapshots are self-healing; cron is an optimisation

**pg_cron is confirmed healthy on this project** (audited 2026-09-03): version
1.6.4, both `muqaddim-rudad-*` jobs active against the right database, and
`muqaddim-rudad-sweep` has run 8 times with 8 successes and 0 failures. The
snapshot job can therefore be a cron entry alongside the sweep.

Self-healing stays anyway, because the failure modes are not symmetrical.
`99h_rudad_jobs.sql` schedules jobs inside an `IF EXISTS (pg_extension)` test
that runs once at apply time, so on a NEW project — which is exactly what the
rebuild file produces — enabling pg_cron after the patch runs leaves the jobs
unscheduled with nothing to notice it. For the Rudad that fails safe: a missed
sweep merely keeps reports.

**For the dam it would fail fatal** — no cron means the board never opens
again. So the read path checks whether the current period has a snapshot and
creates it if not. pg_cron, when present, only makes the first read of a period
faster. The feature works on a project with no cron at all.

---

## 4. The boards

One screen, one segmented control, in the shape of the supplied reference:
gradient header card, segmented control, white rounded card list.

| Board | Rows are | Faced by | Trailing |
|---|---|---|---|
| Members | people in your circle | own avatar | streak badge |
| Circles | circles, org-wide | Circle IC's avatar | consistency |
| Pockets | pockets, org-wide | Pocket IC's avatar | consistency |

The Circles board is **not** a Nazim screen. Every member can switch to it and
see where their circle stands. The header card shows your own circle's standing
— name, In-Charge's photo, position, no number.

Avatars come from `profiles.avatar_url` / `org_members.avatar_url`, added in
`99s_avatars.sql`. The current leaderboard RPC predates that patch and passes
`url: null`; widening its return type to include the avatar touches nothing
rule 21 protects.

The palette needs no new work: the reference is a blue→violet gradient over a
white card list, and the app is navy→ocean→cyan with `colorNavyMid` as the
single gradient midpoint. The existing podium already sits on that gradient.

### Ranked vs unranked

A circle below the size floor is not ranked. It appears below the board as
building, rather than being given a misleading position. See O-1.

---

## 5. The reveal

The board is always up, always showing **"next ranking in X days"**.

1. **T-1 day** — scheduled local notification.
2. **T-0** — full-screen overlay: a 10→1 countdown, then rows animate into
   their new order. A circle that climbed three places is seen climbing three
   places.
3. **Missed it** — the first open of the ranking screen after a reveal plays a
   short 3-2-1, the champion Lottie, then the same climb. Seen-state is local,
   so it plays once.
4. **Top three** — every member of that circle sees the champion animation and
   their placing, plus an in-app notification.

Same mechanic on all three boards; only the row contents differ.

### It needs no push infrastructure

Firebase was removed from this project, and Supabase Realtime only reaches a
*connected* client — a Realtime "notification" to someone whose app is shut
never arrives.

`adhan_alarm.dart:217` already schedules real OS alarms with `zonedSchedule` +
`AndroidScheduleMode.exactAllowWhileIdle`. Reveal dates are deterministic, so
the T-1 alert is scheduled locally exactly like the fajr adhan. It fires with
the app closed and never touches the network.

**The T-0 notification must be generic** — *"Rankings are in"* — because a
notification scheduled days earlier on device cannot carry a rank the server
computes at that instant. This agrees with the design rather than fighting it:
a notification reading "you placed 2nd" spoils the countdown before it starts.

In-app notifications reuse the existing `in_app_notifications` table, already on the
Realtime publication with `notif_select_own` restricting rows to their owner.

---

## 6. Reuse inventory

Everything below already exists and is either unused or trivially widened.

| Need | Already there |
|---|---|
| Consistency measure | `member_engagement.streak`, trigger-maintained |
| Consistency threshold | `streak_3` achievement, seeded |
| Champion animation | `assets/lottie/leaderboard_champion.json` — shipped, wired to nothing |
| Full-screen ceremony | `achievement_overlay.dart`, the `is_major` path |
| Lottie playback | `lottie_player.dart`, `lottie ^3.1.0` |
| Scheduled local alert | `adhan_alarm.dart` `zonedSchedule` |
| Champion title | `ceremonial_titles`, `titles_provider.dart` |
| Avatars | `avatar_url` on both tables, `99s_avatars.sql` |
| In-app notification | `in_app_notifications` table, already on Realtime |
| Job scheduling | the pg_cron idiom in `99h_rudad_jobs.sql` |
| Gradient and podium | `colorNavyMid`, existing `_Podium` / `_Plinth` |

No new dependencies.

---

## 7. Rule 21 compliance

Enforced the same way it is enforced today — **by return type, not by callers
remembering**. No leaderboard RPC has a points column in its signature, so no
RPC can send one. The existing tests continue to assert this and must stay
green.

---

## 8. Resolved

All three questions the design was left open on were answered by the owner on
2026-09-03.

- **O-1 · The size floor is 3.** A circle needs 3 members to be ranked at all;
  below that it shows as building. The per-member base already removes most of
  the size distortion, so the floor exists only to guard the degenerate
  one-member case where a single person's illness swings the board.
- **O-2 · The champion title is conferred on the In-Charge's profile.**
  Accepted with its consequence: `member_title_assignments` cannot point at a
  circle, so the title travels with the person if they move. No schema change,
  and the existing titles UI is reused as-is.
- **O-3 · Deactivate is pro-rata; delete is a request.** See D-2a. A Circle
  In-Charge can deactivate but not delete, deactivation moves the score by
  nothing, and deletion goes to the Nazim for approval.

---

## 8b. Weekly challenges — decided, deferred to its own plan

`weekly_challenges` exists in the schema with `target`, `reward_points`,
`week_start` and `week_end`, and is currently **RLS-enabled with zero
policies** — deny-all, so no client has ever been able to read it. The feature
behind it has been silently dead since the table was created.

Its intent: short personal challenges, e.g. praying consistently for a week,
that earn points.

**Reward points feed `necki_points`, and nothing else.** Two systems that never
touch:

- **Points** are personal and private (rule 21). Challenges become the first
  thing in the codebase that ever writes `necki_points`, a column nothing has
  incremented since the schema was created.
- **The leaderboard** is gatherings-only and points-free, exactly as designed
  above.

This is not a stylistic preference. Prayer is **self-reported**, `prayer_log`
is **own-rows-only with no In-Charge and no Nazim policy**, and the honours
screen states the rule: *"Prayer is never ranked — the moment it is
competitive, lying to the app starts having a payoff."* A prayer challenge that
fed the leaderboard would need other members' prayer rows to be readable, which
RLS forbids by design, and would create the incentive that rule exists to
prevent. Keeping the reward on the private side makes prayer challenges
entirely legitimate.

**Gap:** there is no table recording progress toward a challenge. `target` and
`reward_points` describe the challenge; nothing describes how far anyone has
got. Reusing the table needs one, plus a read policy so it stops being
deny-all.

---

## 9. Testing

- The formula: fixtures for the small-versus-large case in D-2, both
  directions.
- Consistency bounded 0–1 for empty, all-consistent and none-consistent
  circles.
- Period boundary arithmetic across a year end and a leap year.
- A snapshot self-heals when no cron has ever run.
- Rule 21: existing tests stay green, new RPCs asserted points-free.
- A circle below the size floor is unranked, not position 0.
