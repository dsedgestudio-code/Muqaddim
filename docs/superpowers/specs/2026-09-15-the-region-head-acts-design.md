# The region head acts — design

**Status:** awaiting owner review
**Date:** 2026-09-15
**Owner's framing:** *"the Nazim-e-Ilaqa's dashboard is rather simple… but the
moment he drills into the vacant halqa, it makes him the acting halqa Nazim.
His dashboard will completely change. Everything that a Nazim can do he can do.
There will be no new things — he will just become that Nazim. Obviously he will
have a back button."*

---

## The finding this design rests on

The region tier looked like a large build. It is not, because **the database
already grants exactly the authority the owner described.**

```sql
is_nazim_of(p_halqa)  =  you are that halqa's active Nazim
                      OR (you are the region head
                          AND that halqa is in your ilaqa
                          AND that halqa has NO active Nazim)
```

Measured against the live schema:

| gate | count | admits an acting region head? |
|---|---|---|
| `is_nazim_of(halqa_id)` | **73 policies** | yes, already |
| `is_nazim()` — role only | 8 policies | no — and all 8 are *global* tables |
| `is_nazim()` — role only | 2 functions | no — `approve_join_request`, `decide_budget_extension` |
| `my_halqa_id()` | **35 functions** | — the single leverage point |

So the Nazim's entire application would already work for the region head inside
a vacant halqa. One thing stops it: every screen and RPC asks `my_halqa_id()`,
and his is `NULL`.

**⚠️ The whole feature is therefore one column and one function.** Everything
else is UI.

---

## 1. The acting mechanism

### 1.1 The column

`profiles.acting_halqa_id UUID NULL REFERENCES halqas(id)`.

Added to `guard_profile_privileges()`'s guarded list, so it can only be written
through the two functions below and never by a client UPDATE. It sits beside
`role`, `circle_id` and `halqa_id` for the same reason they are guarded: it
decides authority.

### 1.2 The one function that changes

```sql
my_halqa_id()  →  SELECT COALESCE(acting_halqa_id, halqa_id)
                    FROM profiles WHERE id = auth.uid();
```

35 functions and 2 policies follow from this with no edit of their own.

```sql
is_nazim()     →  ... role = 'nazim' ... OR acting_halqa_id IS NOT NULL
```

This picks up the 8 global-table policies and the 2 functions. It is correct
rather than convenient: while acting he *is* the halqa's Nazim, and a Nazim may
edit the shared catalogue, the expense categories and the donation types.

### 1.3 Entering and leaving

```sql
begin_acting(p_halqa UUID)   -- refuses unless ALL of:
                             --   is_ilaqa_head()
                             --   p_halqa.ilaqa_id = my_ilaqa_id()
                             --   no active Nazim in p_halqa
stop_acting()                -- clears it; always allowed
```

### 1.4 ⚠️ The safety property is inherited, not added

Every **write** in the app stays gated on `is_nazim_of()`. That function
already requires the halqa to have no active Nazim. So the instant a halqa
gains a Nazim, the acting head's writes stop being permitted — by a check that
already exists, with nothing new to remember.

`begin_acting` is the only place the vacancy is checked *in advance*; every
statement after it is checked *at the time*. That ordering is the design.

### 1.5 The two ways acting ends

**Normally — he appoints somebody.** `may_appoint_nazims()` resolves to *"if
the ilaqa has a head, only the head"*, so the region head is the only one who
places a Nazim into a halqa. Appointing a Nazim to the halqa he is acting in is
him finishing the job. `assign_nazim_to_halqa()` therefore clears the caller's
`acting_halqa_id` and the app returns him to the region board.

**⚠️ The one race — `settle_seat()`.** A Nazim *between seats* may answer "I am
still here" on the waiting screen and return to `former_halqa_id`. Sequence:
the head displaces Golimar's Nazim → starts acting in Golimar → the displaced
man opens his app and settles back in. He re-occupies the halqa underneath the
acting head.

The database handles it (writes stop). The UI must not lie. **Fix at the
source:** `settle_seat()` clears any `acting_halqa_id` pointing at the halqa it
re-occupies. One statement, in the function that causes the problem.

### 1.6 Acting does not survive a launch

Owner's decision: *every launch starts at the region.*

REST is stateless, so the claim has to live in the database between calls. The
rule is enforced on the client: **`main()` calls `stop_acting()` before the
router reads the profile**, in the same phase that restores the session.

⚠️ A crash therefore leaves the column set for as long as the app is closed.
That is harmless — it grants nothing a fresh `begin_acting` would not, and the
next launch clears it — but it is why the column is not evidence of an active
session and must never be treated as one.

---

## 2. What the Dart side becomes

```dart
Profile.actingHalqaId            // new, from the profile row
bool get isActingNazim  => actingHalqaId != null;
bool get isNazim        => role == 'nazim' || isActingNazim;
bool get isIlaqaHead    => role == 'nazim_ilaqa';   // stays true while acting
```

`isIlaqaHead` deliberately remains true: it is how he keeps region visibility
and how the app knows to show the way back.

`dashboardFor(profile)` gains one line **above** the ilaqa branch — acting
sends him to `/nazim`, so he lands in the Nazim application entire, with its
five tabs and every screen behind them.

**The banner is the back button.** A standing bar above every screen while
acting:

```
┌────────────────────────────────────────┐
│  Acting in Golimar            Leave →  │
├────────────────────────────────────────┤
│  (the Nazim dashboard, unchanged)      │
```

It is not dismissible. It is the only thing that distinguishes his two modes,
and a Nazim who forgets which halqa he is inside is the failure this feature
can produce.

---

## 3. The region screens

Kept **simple**, per the owner. The board is the screen.

- A **vacant** row is enterable — "Act as Nazim" — and leads to §1.
- An **occupied** row opens read-only, with **"Raise with the Nazim"**: a
  flag that writes a row, notifies that halqa's Nazim and lands as a task.
  Oversight with teeth, no override. Reuses `nazim_nudges` and the
  notification path from patches 196/197 with a region scope.
- A region-wide message **to the Nazims only**.
- **Region handover** — `hand_over_ilaqa(successor)`, successor must be a
  sitting Nazim; `seat_ilaqa()` from outside stays. Both routes, per the owner.

### ⚠️ Open, and the reason this document is not finished

Earlier in the same conversation the owner selected four region-level views —
Rudad compliance, money, programmes and attendance, and read-only drill-down —
**and an unexplained "Other"**. He then said the dashboard should be "rather
simple". Those two answers pull in opposite directions, and the "Other" was
never named.

**This is the one thing to settle at review.** Options: the four views become
More tiles behind a simple board; or they become tabs; or the board is the
whole screen and the views wait. Nothing here should be built until that is
decided, because it is the difference between one screen and five.

---

## 4. `org_settings`, by the owner's criterion

His rule: *"some things should be shared — the library is something everyone
needs. Use that as the criterion."*

`org_settings` is a global key/value table with no `halqa_id` and no seal, and
holds exactly four keys.

| key | verdict | why |
|---|---|---|
| `latitude` | **shared** | HALQA.md: an ilaqa is based in one city |
| `longitude` | **shared** | same |
| `timezone` | **shared** | same |
| `area_name` | **per halqa** | it is the halqa's own name |

**`area_name` is deleted rather than scoped.** `halqas.name` already holds
"Paposh", and patches 196/197 already moved notifications onto it. Reading
`halqas.name` everywhere leaves the schema with one column fewer instead of one
more.

### The moon

`ramadan_start`, `eid_ul_fitr` and `eid_ul_adha` have **never been written** —
no season has ever been declared, so nothing is wrong today.

Owner's decision: **shared across the region, and only the region head
declares it.** "The moon" moves from the Nazim's More section to the region
head's — falling back to the Nazim when no ilaqa head exists, mirroring
`may_appoint_nazims()` exactly, so a single-halqa organisation still works.

---

## 5. Phases

Each stands alone and is worth shipping without the next.

1. **Acting.** The column, `my_halqa_id()`, `is_nazim()`, `begin_acting`,
   `stop_acting`, the two clears (§1.5), the launch clear (§1.6), the Dart role
   change, the banner. **This is the owner's actual request.**
2. **The board's two row kinds** — enter a vacant halqa, read-only an occupied
   one, plus "Raise with the Nazim".
3. **Region handover** and the message to Nazims.
4. **`org_settings`** — delete `area_name`, move the moon.
5. **The four region views** — only once §3's open question is answered.

---

## 6. Testing

- **The acting grant, proved with a second tenant.** Extend patch 167's
  rehearsal: a region head acting in a vacant halqa may write there; the same
  head may NOT write in an occupied one; and neither may he write in a halqa
  outside his ilaqa. Rolls back, like 167.
- **The race**, as a test: displace, act, `settle_seat`, assert the acting
  claim is gone.
- **`my_halqa_id()` under acting**, asserted directly — it is the hinge that 35
  functions hang on.
- **A guard that `acting_halqa_id` is in the guarded-field list**, because the
  whole model collapses if a client can set it.
- Goldens for the banner and for the board's two row kinds.

---

## 7. Deliberately not built

- **An Ilaqa Rudad.** HALQA.md defers it and nothing has changed that.
- **A recursive `org_units` tree.** HALQA.md rejects it with reasoning: the
  tiers differ in behaviour, not depth.
- **Acting in an occupied halqa.** That is an override, and the owner chose
  "act through a request".
