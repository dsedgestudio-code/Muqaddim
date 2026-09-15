# The Nazim-e-Ilaqa assumes the vacant Nazim seat — design

**Status:** awaiting owner review
**Date:** 2026-09-15

---

## The model, in the owner's words

> The Ilaqa is the building. Each Halqa is a block. The Nazim-e-Ilaqa manages
> the building. If one block has no manager, the building manager temporarily
> becomes that block's manager until a permanent manager is appointed.

| the building | the app |
|---|---|
| Building | Ilaqa |
| Block | Halqa |
| Block manager | Nazim |
| Building manager | Nazim-e-Ilaqa |
| Missing block manager | vacant Halqa |
| Building manager temporarily becomes that block's manager | **Acting as Nazim** |

**He is not a substitute admin. He is the substitute Nazim.** That single
distinction is why the existing Nazim application is reused rather than a new
one being built: he is not visiting the halqa with special powers, he is
sitting in its seat.

⚠️ **Model it as "assumes the vacant Nazim seat", never as "acting in a
halqa".** The second phrasing invites a separate admin interface, which is
exactly what this design avoids. UI string: **`Acting as Nazim — Golimar`**.

---

## What is his, what is borrowed, what is never his

Settled by the owner, and it resolves the apparent conflict between *"he gains
no new administrative power"* and *"he allots budget to each halqa"*:

**HIS OWN — building-level work no block manager has ever done**
- appoint, remove and displace a Nazim *(built)*
- **allot a budget ceiling to each halqa** *(new — §4)*
- **rank the halqas and award prizes** *(new — §5)*
- declare the moon *(moves to him — §6)*
- send a message to the Nazims *(new)*
- hand over his own seat *(new)*
- the ordinary utilities — prayer times, Qibla, the adhan *(reuse)*

**BORROWED — only while a block has no manager**
- everything a Nazim does, inside that one halqa

**NEVER**
- anything inside a halqa that has a sitting Nazim. There his only verb is
  **"Raise with the Nazim"** — a flag that notifies and creates a task, and
  overrules nobody.

---

## 1. The seat mechanism

### The finding this rests on

The database already grants precisely this authority.

```sql
is_nazim_of(p_halqa)  =  you are that halqa's active Nazim
                      OR (you are the region head
                          AND that halqa is in your ilaqa
                          AND that halqa has NO active Nazim)
```

Measured against the live schema:

| gate | count | admits him in a vacant halqa? |
|---|---|---|
| `is_nazim_of(halqa_id)` | **73 policies** | yes, already |
| `is_nazim()` — role only | 8 policies | no — all 8 are *global* tables |
| `is_nazim()` — role only | 2 functions | no — `approve_join_request`, `decide_budget_extension` |
| `my_halqa_id()` | **35 functions** | — the hinge |

The Nazim's whole application would already work for him. One thing stops it:
every screen and RPC asks `my_halqa_id()`, and his is `NULL`.

### 1.1 One column

`profiles.assumed_seat_halqa_id UUID NULL REFERENCES halqas(id)`

Named for the seat, per the model above. Added to
`guard_profile_privileges()`'s guarded list, beside `role` and `halqa_id`, for
the same reason they are guarded: it decides authority, so only the two
functions below may write it.

### 1.2 One function

```sql
my_halqa_id()  →  COALESCE(assumed_seat_halqa_id, halqa_id)
is_nazim()     →  ... OR assumed_seat_halqa_id IS NOT NULL
```

35 functions and 2 policies follow from the first with no edit of their own.
The second picks up the 8 global-table policies and the 2 functions — correct
rather than convenient, because a Nazim may edit the shared catalogue, the
expense categories and the donation types, and while he holds the seat he is
one.

### 1.3 Taking and leaving the seat

```sql
take_nazim_seat(p_halqa UUID)   -- refuses unless ALL of:
                                --   is_ilaqa_head()
                                --   p_halqa.ilaqa_id = my_ilaqa_id()
                                --   p_halqa has no active Nazim
leave_nazim_seat()              -- always allowed
```

### 1.4 ⚠️ The safety property is inherited, not added

Every **write** stays gated on `is_nazim_of()`, which already requires the
halqa to be vacant. The instant it gains a Nazim, his writes stop being
permitted — by a check that already exists.

`take_nazim_seat` checks the vacancy once, in advance. Every statement after it
is checked at the time. **That ordering is the design**, and it is why no new
security code is written.

### 1.5 The two ways the seat ends

**Normally — he appoints somebody.** `may_appoint_nazims()` resolves to *"if
the ilaqa has a head, only the head"*, so he is the only one who places a
Nazim. Appointing to the halqa he is sitting in is him finishing the job:
`assign_nazim_to_halqa()` clears his `assumed_seat_halqa_id` and the app
returns him to the board.

**⚠️ The one race — `settle_seat()`.** A Nazim *between seats* may answer "I am
still here" on the waiting screen and return to `former_halqa_id`. So: the head
displaces Golimar's Nazim → takes the seat → the displaced man opens his app
and settles back in, re-occupying it underneath him.

Fixed at the source: `settle_seat()` clears any `assumed_seat_halqa_id`
pointing at the halqa it re-occupies. One statement, in the function that
causes the problem.

### 1.6 The seat does not survive a launch

Owner's decision: every launch starts at the region.

REST is stateless, so the claim must live in the database between calls. The
rule is enforced on the client: **`main()` calls `leave_nazim_seat()` before
the router reads the profile.**

⚠️ A crash leaves the column set while the app is closed. Harmless — it grants
nothing a fresh `take_nazim_seat` would not — but it is why the column is never
evidence of a live session.

### 1.7 What Golimar's members see

**The seat is visibly vacant and he is standing in it.** Their header reads
*"No Nazim — Nazim-e-Ilaqa Karachi is acting"*. He does not silently appear as
their Nazim.

The vacancy is information the members are entitled to: it tells them a
permanent appointment is coming and explains why decisions are being made by
somebody they did not meet.

---

## 2. What the Dart side becomes

```dart
Profile.assumedSeatHalqaId
bool get isActingNazim => assumedSeatHalqaId != null;
bool get isNazim       => role == 'nazim' || isActingNazim;
bool get isIlaqaHead   => role == 'nazim_ilaqa';   // stays true while acting
```

`isIlaqaHead` deliberately stays true: it is how he keeps region visibility and
how the app knows to offer the way back.

`dashboardFor(profile)` gains one line **above** the ilaqa branch, so acting
sends him to `/nazim` — the Nazim application entire, five tabs, every screen.

**The banner is the back button**, standing above every screen, not
dismissible:

```
┌────────────────────────────────────────┐
│  Acting as Nazim — Golimar    Leave →  │
├────────────────────────────────────────┤
│  (the Nazim dashboard, unchanged)      │
```

It is the only thing distinguishing his two modes, and a head who forgets which
halqa he is inside is the failure this feature can produce.

---

## 3. His own surface — a board, not a dashboard

Owner: *"less of a dashboard, more of a board… but give him more options."*

Four tabs:

| tab | what it is |
|---|---|
| **Halqas** | the board. A vacant row is enterable; an occupied row opens read-only with "Raise with the Nazim" |
| **Standings** | the sealed halqa leaderboard — §5 |
| **Budgets** | allot each halqa its ceiling — §4 |
| **More** | message the Nazims · the moon · region handover · problem reports · audit log · prayer times & Qibla · his year |

---

## 4. Budget — a ceiling the Nazim divides up

He sets Golimar's total for the month. Golimar's Nazim then splits it among his
circles, pockets and bazm, and **cannot exceed the total**.

```
Nazim-e-Ilaqa sets:   Golimar   Rs 50,000
                           ↓
Golimar's Nazim splits it:
     Circle 1    Rs 20,000
     Circle 2    Rs 18,000
     Pocket A    Rs 12,000
                 ──────────
                 Rs 50,000   ← may not exceed
```

**Schema.** `budgets.scope` is today constrained to `'circle' | 'pocket' |
'bazm'`. It gains `'halqa'`, with `scope_id` = the halqa id. One CHECK widened;
no new table.

**Enforcement** is a trigger on `budgets`: for any write with scope circle,
pocket or bazm, the sum for that halqa-month must not exceed the halqa ceiling
for the same month. Written as a trigger rather than in the app because the
app is not the only writer — `decide_budget_extension` writes budgets too.

**⚠️ Extensions gain a second level, and this is the consequence to notice.**
Today a circle In-Charge requests more and the Nazim decides. Now the Nazim
himself may have no headroom, so `request_budget_extension` with `scope =
'halqa'` goes to the **region head**. The existing function already routes to
"whoever owns the next level up" — patch 197 scoped it to the halqa's Nazim;
this extends the same shape one tier.

**No region money exists.** A ceiling is a limit, not a transfer. Nothing in
the app models a region fund and this design does not add one.

---

## 5. Standings — sealed, like the circle board

Owner: sealed per period, as the circle and pocket boards already are. A prize
needs a result that cannot move after it is awarded.

**Today's halqa board is live**: it recomputes on every read as the average of
each halqa's ranked circles for the current calendar year. Good to look at,
wrong to award from.

**Change:** reuse the existing period machinery (`leaderboard_seasons`,
`leaderboard_standings`, the nightly snapshot cron) and add a halqa tier that
freezes at period end. The live board stays, clearly labelled as live; the
sealed one is what wins.

**⚠️ And a rule it currently breaks.** PRODUCT.md: *"No board may ever produce
a tie. Every ranking ends on a primary key."* The halqa board's final tie-break
is `name` — text, not a key. Two halqas could in principle share one. Ends on
`halqas.id` instead.

---

## 6. `org_settings`, by the owner's criterion

His rule: *some things should be shared — the library is something everyone
needs.*

Four keys exist, and no more.

| key | verdict | why |
|---|---|---|
| `latitude` | **shared** | HALQA.md: an ilaqa is based in one city |
| `longitude` | **shared** | same |
| `timezone` | **shared** | same |
| `area_name` | **deleted** | it is the halqa's own name, and `halqas.name` already holds it |

`area_name` is removed rather than scoped. Patches 196/197 already moved
notifications onto `halqas.name`; reading it everywhere else leaves the schema
with one column fewer instead of one more.

**The moon.** `ramadan_start`, `eid_ul_fitr` and `eid_ul_adha` have never been
written — no season has ever been declared, so nothing is wrong today. Owner's
decision: **shared across the region, declared only by the region head.** "The
moon" moves from the Nazim's More to his, falling back to the Nazim when no
ilaqa head exists — mirroring `may_appoint_nazims()`, so a single-halqa
organisation still works.

---

## 7. Phases

Each stands alone and is worth shipping without the next.

1. **The seat.** §1 and §2 — the column, `my_halqa_id()`, `is_nazim()`, the two
   RPCs, the three clears, the Dart role change, the banner, the members' view.
   **This is the owner's core request.**
2. **The board's two row kinds** — enter a vacant halqa, read-only an occupied
   one, "Raise with the Nazim".
3. **Budget ceilings** — §4, including the second-level extension.
4. **Sealed standings** — §5.
5. **`org_settings` and the moon** — §6.
6. **Region handover, the message to Nazims, utilities in More.**

---

## 8. Testing

- **The seat grant, proved with a second tenant.** Extend patch 167's
  rehearsal: the head may write in a vacant halqa of his ilaqa; may NOT write
  in an occupied one; may NOT write in a halqa outside his ilaqa. Rolls back.
- **The race:** displace, take the seat, `settle_seat`, assert the claim is
  gone.
- **`my_halqa_id()` under a held seat**, asserted directly — 35 functions hang
  on it.
- **A guard that `assumed_seat_halqa_id` is in the guarded-field list.** The
  whole model collapses if a client can set it.
- **The budget ceiling trigger:** a split that fits is accepted, one that
  exceeds is refused, and `decide_budget_extension` cannot push it over either.
- **The sealed board never moves** once its period closes.
- Goldens: the banner, the board's two row kinds, the members' vacant header.

---

## 9. Deliberately not built

- **An Ilaqa Rudad.** HALQA.md defers it; nothing has changed that.
- **A recursive `org_units` tree.** HALQA.md rejects it with reasoning — the
  tiers differ in behaviour, not depth.
- **A region fund.** §4 is a ceiling, not money.
- **Acting in an occupied halqa.** That is an override; the owner chose
  "Raise with the Nazim".
