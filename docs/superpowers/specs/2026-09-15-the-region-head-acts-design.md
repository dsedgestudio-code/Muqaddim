> ⚠️ **SUPERSEDED — do not build from this.**
> Replaced by `2026-09-15-the-tier-ladder-design.md`, which folds in the zone
> cut-off, committees, denormalised ancestry and the four problems found
> afterwards. Kept only because the reasoning it records is still the reasoning.

# The Ilaqa tier — design

**Status:** awaiting owner review — and now DEPENDS on the unit tree
**Date:** 2026-09-15
**Depends on:** `2026-09-15-the-unit-tree-design.md`

> ⚠️ **SUPERSEDED IN TWO PLACES, read the unit tree first.**
>
> This document was written when the Ilaqa was believed to be the top of the
> organisation. It is not: real people hold **Zone** and **Nazim-e-Karachi**
> seats today. Built one at a time, each tier repeats this whole document.
>
> · §2's `can_see_ilaqa` is replaced by the tree's `can_see_unit`, which works
>   for every tier instead of one.
> · §5's ceiling **trigger is wrong**. The owner's ruling: an overspend is
>   RECORDED, never refused — it becomes an accountability line in the report,
>   not a failed write in the middle of a month-close.
> · §4's Ilaqa wall reaches **the Nazims**, who forward to their own halqa
>   walls. It does not reach every member automatically; that would take
>   editorial control of a wall away from its Nazim.
>
> Everything about **the seat** (§3) stands unchanged and is independent of the
> tree. It can be built today.

---

## The organising principle: a ladder

> *"Think of how a halqa and a circle communicate — the same way an ilaqa and a
> halqa will communicate. Basically think of it as a ladder: the frame is the
> same and everything is the same, but a step higher."* — the owner

Everything below follows from that one sentence. **Whatever a halqa is to its
circles, the ilaqa is to its halqas.** Nothing is invented for the region; the
existing relationship is lifted one rung.

| the relationship | circle → halqa | halqa → ilaqa |
|---|---|---|
| parent sets a budget ceiling | Nazim sets circle budgets | **head sets halqa budgets** |
| child asks for more | circle IC → Nazim | **Nazim → head** |
| parent prods the children | Nazim nudges circle ICs | **head nudges Nazims** |
| parent sees the roll-up | circles roll into halqa finance | **halqas roll into ilaqa finance** |
| parent reads the reports | Nazim reads circle Rudads | **head reads halqa Rudads** |
| the noticeboard | circle wall → **halqa wall** | **ilaqa wall** |
| gatherings | circle → **halqa programmes** | **ilaqa programmes** |
| who the roster is | circle members → halqa members | **the Nazims** |
| standing in for a missing head | — | **head takes a vacant Nazim seat** |

And the building the owner used to explain it:

> The Ilaqa is the building. Each Halqa is a block. The Nazim-e-Ilaqa manages
> the building. If one block has no manager, the building manager temporarily
> becomes that block's manager until a permanent manager is appointed.

⚠️ **He is not a substitute admin. He is the substitute Nazim.** That is why
the existing Nazim application is reused rather than a second one built.

---

## 1. `org` means *halqa*, and the rename is free today

Every "Jamiat X" in the app is really "halqa-wide X". The database already says
so, in the scope enums:

```
wall_posts.wall_type  =  circle | pocket | bazm | org      ← 'org' IS the halqa
programs.scope        =  circle | pocket | bazm | org      ← same shape
```

So the rename is not cosmetic — it corrects a name that was always one rung
off, and it makes room for the rung above.

**Owner's decision: rename the database too.** Measured, and it is free right
now:

```
live rows using 'org'   wall_posts 0 · programs 0 · tasks 0
policies naming 'org'   2
functions naming 'org'  1
Dart references        16
```

**Nothing to migrate.** One wall post exists and it is a circle post. This is
the cheapest this change will ever be; every week of use makes it dearer.

| today | after |
|---|---|
| `scope = 'org'` | `scope = 'halqa'` |
| "Jamiat Wall" | **"Halqa Wall"** |
| "Jamiat Programmes" | **"Halqa Programmes"** |
| — | `scope = 'ilaqa'`, **"Ilaqa Wall"**, **"Ilaqa Programmes"** |

---

## 2. ⚠️ The seal fights region-level content — the one real obstacle

Every one of these tables is sealed with `can_see_halqa(halqa_id)`. A row that
belongs to the **Ilaqa** belongs to no single halqa, so its `halqa_id` is NULL
— and the seal reads `p_halqa IS NOT NULL AND …`, which is **false**.

**A region-wide wall post would be invisible to everybody, including whoever
wrote it.**

### The fix, in the one place it belongs

A sibling to the function that already decides everything:

```sql
can_see_ilaqa(p_ilaqa uuid)  -- true when p_ilaqa is the ilaqa of MY halqa,
                             -- or I am its head
```

Tables that gain an `ilaqa_id` get the widened seal:

```sql
USING (can_see_halqa(halqa_id) OR can_see_ilaqa(ilaqa_id))
```

⚠️ **156's sealing loop must learn this.** It auto-seals every RLS table
carrying a `halqa_id` with the plain expression. Two tables now need a
different one — precedented, because `audit_log` and `profiles` already have
their own branches in that loop. The carve-out goes there, not in a hand-edited
policy that the next re-seal would silently overwrite.

**Visibility follows the ladder:** the halqa wall is visible to everyone in the
halqa, so the ilaqa wall is visible to everyone in the ilaqa.

---

## 3. The seat — he stands in for a missing Nazim

### The finding this rests on

| gate | count | admits him in a vacant halqa? |
|---|---|---|
| `is_nazim_of(halqa_id)` | **73 policies** | yes, already |
| `is_nazim()` — role only | 8 policies | no — all 8 are *global* tables |
| `is_nazim()` — role only | 2 functions | no |
| `my_halqa_id()` | **35 functions** | — the hinge |

```sql
is_nazim_of(p_halqa) = you are that halqa's active Nazim
                    OR (you are the region head
                        AND that halqa is in your ilaqa
                        AND that halqa has NO active Nazim)
```

The Nazim's whole application already works for him. One thing stops it: every
screen asks `my_halqa_id()` and his is `NULL`.

### One column, one function

```sql
profiles.assumed_seat_halqa_id UUID NULL      -- guarded, like role and halqa_id
my_halqa_id()  →  COALESCE(assumed_seat_halqa_id, halqa_id)
is_nazim()     →  ... OR assumed_seat_halqa_id IS NOT NULL
take_nazim_seat(p_halqa)   -- head + in his ilaqa + vacant
leave_nazim_seat()
```

### ⚠️ The safety property is inherited, not added

Writes stay gated on `is_nazim_of()`, which already requires the halqa to be
vacant. The instant it gains a Nazim his writes stop being permitted, by a
check that already exists. `take_nazim_seat` checks once in advance; every
statement after it is checked at the time. **That ordering is the design.**

### The three ways the seat ends

1. **He appoints somebody** — `may_appoint_nazims()` resolves to *"if the ilaqa
   has a head, only the head"*, so he is the only one who places a Nazim.
   `assign_nazim_to_halqa()` clears the seat: he has finished the job.
2. **⚠️ `settle_seat()`** — a Nazim between seats may answer "I am still here"
   and return to `former_halqa_id`, re-occupying the halqa underneath him.
   Fixed at the source: `settle_seat()` clears any seat claim on that halqa.
3. **Launch** — the seat does not survive one. `main()` calls
   `leave_nazim_seat()` before the router reads the profile.

### What Golimar's members see

**"No Nazim — Nazim-e-Ilaqa Karachi is acting."** The vacancy stays visible. It
tells them a permanent appointment is coming and explains who is deciding.

### Dart

```dart
bool get isActingNazim => assumedSeatHalqaId != null;
bool get isNazim       => role == 'nazim' || isActingNazim;
bool get isIlaqaHead   => role == 'nazim_ilaqa';   // stays true while acting
```

`dashboardFor()` gains one line above the ilaqa branch. A standing,
non-dismissible banner is the way back:

```
┌────────────────────────────────────────┐
│  Acting as Nazim — Golimar    Leave →  │
├────────────────────────────────────────┤
│  (the Nazim dashboard, unchanged)      │
```

---

## 4. His own tier — the Nazim's shape, one rung up

**Five tabs, mirroring the Nazim exactly**, because that is the ladder:

| Nazim | Nazim-e-Ilaqa |
|---|---|
| Dashboard | **Dashboard** — halqas, members, Rudad %, money, vacancies |
| Circles | **Halqas** — vacant rows enterable; occupied rows read-only |
| Leaderboard | **Standings** — the sealed halqa board (§6) |
| Members | **Nazims** — every Nazim, add one, act where there is none |
| More | **More** — below |

**More**, matching the Nazim's list one rung up: Ilaqa Wall · Ilaqa Programmes
· Finance · Budgets · Rudad (read) · Library · Send a nudge · Reported problems
· Audit log · The moon · Prayer times & Qibla · Hand over my ilaqa · My year.

---

## 5. Finance — the same frame, a step higher

Owner: *"he can see the total budget, give budget, and approve extension, but
only to halqa."*

```
Nazim-e-Ilaqa sets:   Golimar   Rs 50,000
                           ↓
Golimar's Nazim splits it:   Circle 1  20,000
                             Circle 2  18,000
                             Pocket A  12,000
                             ────────────────
                                       50,000   ← may not exceed
```

- `budgets.scope` gains `'halqa'`, `scope_id` = the halqa. One CHECK widened.
- A **trigger** enforces the ceiling: circle + pocket + bazm budgets for a
  halqa-month may not exceed that halqa's ceiling. A trigger rather than app
  code, because `decide_budget_extension` also writes budgets.
- **Extensions gain a second rung**, exactly as the ladder predicts:
  `request_budget_extension` at `scope = 'halqa'` routes to the head. Patch 197
  already scoped that function to "whoever owns the next level up"; this
  extends the same shape.
- **No region wallet.** A ceiling is a limit, not a transfer. The ilaqa's
  finance screens are the halqas' money rolled up, the way a halqa's are its
  circles' rolled up.

---

## 6. Standings — sealed, because a prize cannot move

Today's halqa board recomputes live on every read. Good to look at, wrong to
award from.

- Reuse `leaderboard_seasons` / `leaderboard_standings` and the nightly cron,
  adding a halqa tier that freezes at period end.
- The live board stays, labelled live. The sealed one is what wins.
- ⚠️ **A rule it currently breaks:** PRODUCT.md says *every ranking ends on a
  primary key*. The halqa board's last tie-break is `name`. Ends on
  `halqas.id`.

---

## 7. Ilaqa programmes — turnout by halqa, not by person

Owner: *"everyone, but sometimes just the Nazims. The attendance is marked
like: halqa 1, how many people did you bring? 4. And halqa B? 6."*

**This is the right model and it dissolves the hard problem.** Marking
individuals across halqas would break attendance out of its halqa scope.
Counting per halqa does not.

```
ILAQA PROGRAMME — "Regional planning meeting"
    Paposh       brought  4
    Nazimabad    brought  6
    Golimar      brought  0
    guests                3
    ─────────────────────────
    attendance           13   ← derived, never written
```

- New table `program_halqa_turnout (program_id, halqa_id, headcount)`.
- ⚠️ **`programs.attendance` stays derived.** The existing trigger gains a
  branch: for `scope = 'ilaqa'`, attendance is the sum of turnouts plus
  `guest_count`. The rule that nothing writes `programs.attendance` directly is
  not bent.
- One mechanism serves both cases the owner named: a halqa that brought only
  its Nazim reports 1.

---

## 8. Rudad — he reads, the Ilaqa does not file

Owner: he reads every halqa's Rudad. **No Ilaqa Rudad**, which is what
HALQA.md already decided and deferred, and nothing here changes that.

---

## 9. `org_settings`

| key | verdict |
|---|---|
| `latitude`, `longitude`, `timezone` | **shared** — an ilaqa is one city |
| `area_name` | **deleted** — `halqas.name` already holds it |
| the moon | **shared, declared only by the head**, falling back to the Nazim when no head exists |

---

## 10. Phases

Honest scale: the Nazim tier is 29 screens. Parity is reached by teaching
existing screens a **scope**, not by duplicating them — one Wall screen serving
circle, pocket, halqa and ilaqa. That is the difference between a month and a
week, and it is the approach throughout.

1. **The rename.** `org` → `halqa`, labels and database. Free today, dearer
   every week. Ships alone, changes no behaviour.
2. **The seat.** §3 — the owner's original request.
3. **`can_see_ilaqa` and the seal carve-out.** §2 — nothing region-level can
   exist before this.
4. **The tier's own screens.** §4, on scoped reuse.
5. **Budget ceilings**, §5, including the second-rung extension.
6. **Ilaqa programmes and turnout**, §7.
7. **Sealed standings**, §6.
8. **`org_settings` and the moon**, §9.

---

## 11. Testing

- **The seat, proved with a second tenant** — extend patch 167: he may write in
  a vacant halqa of his ilaqa, may NOT in an occupied one, may NOT outside his
  ilaqa. Rolls back.
- **The `settle_seat` race**, as a test.
- **`my_halqa_id()` under a held seat**, asserted directly — 35 functions hang
  on it.
- **`assumed_seat_halqa_id` is in the guarded-field list.** The model collapses
  without it.
- **`can_see_ilaqa`**: a member of halqa A sees the ilaqa wall; a member of
  another ilaqa does not.
- **The ceiling trigger**: a split that fits passes, one that exceeds is
  refused, and `decide_budget_extension` cannot push it over.
- **Turnout sums into `programs.attendance`** and nothing writes it directly.
- **The sealed board never moves** once its period closes.
- Goldens: the banner, the two row kinds, the members' vacant header.

---

## 12. Deliberately not built

- **An Ilaqa Rudad** — §8.
- **A region wallet** — §5. A ceiling is not money.
- **A recursive `org_units` tree** — HALQA.md rejects it: the tiers differ in
  behaviour, not depth.
- **Acting in an occupied halqa** — that is an override. There his only verb is
  "Raise with the Nazim".
- **Cross-halqa individual attendance** — §7 replaces the need for it.
