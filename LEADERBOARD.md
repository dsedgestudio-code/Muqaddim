# Standings, prayers, and how a person is ranked

Agreed with the owner, 2026-09-07. The contract the implementation is checked
against; where the code and this file disagree, one of them is wrong and it has
to be decided rather than guessed. Same standing as `HALQA.md`.

## What changes, in one paragraph

The leaderboard period stops being a 10-day slice of the calendar year and
becomes **half a month**, sizing itself to February and April alike. Members
get a **score** for the first time — they have only ever been ranked on their
attendance streak — and **prayers are part of it**, worth more than attendance,
so a man who prays everything can outrank a better attender. The Members board
gains a **toggle** between his own circle and the whole halqa. And **no board
may ever produce a tie**, under any input.

## The period

⚠️ **HALF A MONTH, DYNAMICALLY SIZED.** The 1st to the 15th, then the 16th to
the last day of the month. February's second half is 13 or 14 days; April's is
15. 24 periods a year, and the reset always lands on a date a member can hold
in their head.

```
period_index(day)  = (month - 1) * 2  +  (day >= 16 ? 1 : 0)      -- 0..23
period_start(y, i) = make_date(y, i/2 + 1, i%2 = 0 ? 1 : 16)
period_end(y, i)   = i%2 = 0 ? the 15th : last day of that month
```

The old scheme was `(day_of_year - 1) / 10`, indices 0..36, which had no
relationship to months at all and drifted a day every year.

⚠️ **THE PERIODS STAY GLOBAL** — one clock for the whole region, per HALQA.md.
Only the STANDINGS are per halqa.

### The one hazard in switching

`leaderboard_seasons` is `UNIQUE (year, period_index)` and holds one row from
the old scheme: **2026 / index 24**. New indices run 0..23, so nothing
collides — but that is luck, not design, and something else does break:

⚠️ `leaderboard_build_snapshot()` picks the previous season with
`ORDER BY year DESC, period_index DESC LIMIT 1`. **Index 24 outranks every new
index forever**, so every new season would compute its "previous rank" against
August 2026 and the movement arrows would be wrong permanently, with nothing
on screen to say so.

The fix is right independent of this change: **order seasons by `opens_on`**,
which is the actual chronology, not by a label that is only chronological by
accident.

## The member score

Members have never had a score. `leaderboard_members()` ranks on
`streak DESC, longest_streak DESC, id` and nothing else. This gives them one,
in the shape the circle formula already uses.

```
a_rate = programmes he attended  ÷  programmes his circle held this period
p_rate = prayers prayed on time  ÷  prayers possible this period
score  = a_rate  +  PRAYER_WEIGHT × p_rate
```

Both rates land on 0..1, and that is the point.

⚠️ **RATES, NOT COUNTS, BECAUSE THE BOARD IS HALQA-WIDE NOW.** The old board
was scoped to one circle, so everybody on it had the same number of programmes
to attend and counting was fair. Across a halqa they do not: a member whose
circle held ten programmes and one whose circle held two would be ranked on
something neither of them controls. Dividing by opportunities is the same
correction `leaderboard_circle_scores` already makes with
`attendances / effective_members`.

### PRAYER_WEIGHT = 3

The owner's words: *"how far prayers can move a person is basically two points
above a person who has a perfect attendance"*, and *"prayers are more
important"*. Perfect attendance scores 1, so a perfect prayer record must score
3 — one point of parity plus the two.

⚠️ **ONE NAMED CONSTANT, IN ONE FUNCTION.** It is a judgement about how much a
congregation values prayer against attendance, not a fact, and the first month
of real numbers may say it is wrong. Retuning must be one edit.

| | attends | prays | score |
|---|---|---|---|
| A | 6 of 6 | none | 1.00 |
| B | none | 75 of 75 | 3.00 |
| C | 6 of 6 | 75 of 75 | 4.00 |
| D | 3 of 6 | 60 of 75 | 2.90 |
| E | 6 of 6 | 45 of 75 | 2.80 |

D outranks E on prayers alone despite attending half as much. That is the
feature, stated plainly so nobody reports it as a bug.

### Why there is no separate consistency multiplier

The circle formula multiplies by a consistency rate. A member's version was
drafted as "share of the period's days he did something" and **thrown away**:
prayers are available every day and programmes are not, so a member whose
circle held six programmes could only ever be "active" on six days and the
multiplier punished him for his circle's calendar. `a_rate` and `p_rate` ARE
consistency — each is a share of what was available to that person.

Steadiness earns its place as the **first tie-breaker** instead, where it can
only ever separate equals.

## ⚠️ No board may produce a tie

Owner's instruction: *"even if there are conditions that can make a tie, it
shouldn't be a tie."*

Every ranking ends in a column that is unique by construction, so
`ROW_NUMBER()` can never emit the same position twice:

| board | ordering |
|---|---|
| Members | `score DESC, longest complete-prayer run DESC, p_rate DESC, a_rate DESC, profile_id` |
| Circles | `is_ranked DESC, score DESC, consistency DESC, circle_id` |
| Pockets | `is_ranked DESC, score DESC, consistency DESC, pocket_id` |
| Halqas | `score IS NULL, score DESC, circles DESC, halqa_id` |
| Medals | identical to Members, or the medal contradicts the board |

`ROW_NUMBER()`, never `RANK()`. `RANK()` is what shares a position.

⚠️ **`circle_leaderboard()` IS DELETED.** It is the one function that still
used `RANK()`, over a single key (`streak DESC`) with no tie-break at all — two
members on the same streak shared a place. It was also a second, contradictory
member ranking that **nothing in the app rendered**: `circleLeaderboardProvider`
had no consumer. The circle view the owner asked for is served by the scope
argument below, not by a second implementation that drifts from the first.

## The toggle

The Members board takes a scope: **my circle** or **the whole halqa**. The
member chooses, and the choice is remembered.

It exists because of a real failure: a member leads his own circle, assumes he
leads outright, and does not — *"the prizes go to the people ranking highest of
the halqa, not in their circle."* He needs to see both, so he is given both.

Circles and Pockets are org-wide already and have nothing to toggle. There is
no individual board for pocket members — a pocket ranks as a pocket, and its
members have no app accounts to rank.

## Prayers

### The four states

| state | colour | scores |
|---|---|---|
| not prayed / not logged | grey | — |
| prayed alone | yellow | yes |
| prayed in congregation | blue | yes |
| qaza — made up late | red | **no** |

⚠️ **CONGREGATION AND ALONE SCORE THE SAME.** The colour tells the In-Charge
the story; it does not move the ranking. Owner's decision.

⚠️ **QAZA SCORES NOTHING.** It is a record, not a credit — *"a prayer that got
mostly neglected, so it's going to be red."* It still appears on the grid,
because the member and his In-Charge both need to see it.

### Logging window: today and yesterday

⚠️ **THE SINGLE MOST IMPORTANT RULE HERE.** The insert policy today is
`prayed_on <= CURRENT_DATE` with **no floor** — a member can sit down and mark
every prayer of the last two years. Harmless while prayers are private and
score nothing; a one-tap route to the top of the board the moment they count.

Today plus yesterday forgives a phone left on charge overnight and nothing
more. Rows already logged are left exactly as they are — no retroactive
deletion of anybody's record.

### Who may see a prayer record

| | sees |
|---|---|
| the member | his own, always |
| his Circle In-Charge | every member of **his own circle**, full grid |
| the Nazim | anyone in his halqa — Rufqa in a list, everyone else by drilling into a circle |
| anybody else | nothing |

The drill-down is **navigation, not permission**: the Nazim may read the whole
halqa; the flat list is just Rufqa because those are the people he manages
directly.

⚠️ **THIS REVERSES `99z_prayer_log.sql`, DELIBERATELY AND ON THE OWNER'S
INSTRUCTION.** That patch argues at length that an In-Charge should see only an
aggregate — *"'Has not logged for eleven days' invites a phone call. 'Missed
Fajr on Tuesday' invites something else, and a member who believes the second
is possible will log what looks good rather than what happened."*

The owner's ruling is that the structural need outweighs it. It is recorded
here so that a future reader finds a decision, not an oversight.

### ⚠️ `prayer_log` has no halqa and no seal

It was safe only because `user_id = auth.uid()` is inherently tenant-proof —
you can read exactly one person's rows and that person is you. **The moment a
cross-member read exists that stops being true**, and it becomes the same class
of hole patch 161 spent a whole patch closing. It gains `halqa_id` and the
restrictive seal in the same patch that opens it up, not afterwards.

## What is deliberately NOT changed

- **Prayers do not cascade into the circle score.** The circle's consistency
  multiplier counts members with `streak >= 3`, and `streak` goes on meaning
  attendance. A circle that prays well does not silently climb the circle
  board; prayers move the member board, which is where the owner put them:
  *"an extra point that everyone gets to have a chance to beat people with
  better attendance. That is all it does."*
- **The Members board stays live**, not a frozen snapshot like Circles. A
  prayer logged this morning moves you this morning — the whole point.
- **`leaderboard_seasons` history is kept.** The old 10-day season stays as a
  row; the new scheme starts at the next period boundary.

## Built, and what was found on the way

Patches 164–166 plus the Dart. Every board verified live to produce **no ties**:
halqa 10/10, circle 5/5, circles 5/5, pockets 3/3 distinct positions. 44 sealed
tables, 0 orphaned rows, today is period 16 (1–15 September).

Three defects surfaced that were not part of the request:

1. ⚠️ **`ORDER BY period_index DESC` picked the wrong previous season.** The one
   surviving 10-day row is index 24; new indices are 0..23, so it would have
   outranked every future season forever and every movement arrow would have
   been permanently wrong. Seasons are ordered by `opens_on` now.
2. ⚠️ **`award_member_medals` would have written NULL-halqa medals.** It ran
   from the cron as `postgres`, where `auth.uid()` is NULL, so
   `member_medals.halqa_id DEFAULT my_halqa_id()` resolved to NULL — sealed
   away from everybody including the person who earned it. Now per halqa,
   written explicitly.
3. ⚠️ **`circle_prayer_support()` had no UI consumer.** It has existed since
   99z and no In-Charge has ever seen it. That, more than anything, is why the
   prayer feature read as missing.

And one promise that had to be withdrawn: the check-in card told every member
*"only you can see which prayers you logged"*. It now says the opposite,
because the opposite is true.

## Still open

- The Year in Review screens still need their design pass.
- `PRAYER_WEIGHT = 3` is a judgement, not a fact. One named constant in
  `member_scores()`; retune it after a month of real numbers.
- The check-in chip does not show which mode was recorded — the grid, one tap
  away, does. Worth revisiting if members find it confusing.
