> ⚠️ **SUPERSEDED — do not build from this.**
> Replaced by `2026-09-15-the-tier-ladder-design.md`, which folds in the zone
> cut-off, committees, denormalised ancestry and the four problems found
> afterwards. Kept only because the reasoning it records is still the reasoning.

# The unit tree — design

**Status:** awaiting owner review
**Date:** 2026-09-15
**Depended on by:** `2026-09-15-the-region-head-acts-design.md` (the Ilaqa
tier), and by the Zone and Nazim-e-Karachi tiers after it.

---

## Why this document exists

The Ilaqa tier was being designed as a one-off. Then the owner named the rest
of the organisation:

```
Nazim-e-Karachi
  └─ Zone  (×4)
      └─ Ilaqa
          └─ Halqa
              ├─ Circle ──→ Pocket
              └─ Bazm   ──→ Pocket
```

**Real people hold the Zone and Karachi seats today.** The app models neither:
there is no `zones` table and the role CHECK allows only `nazim_ilaqa`,
`nazim`, `roofka`, `member`, `guest`.

Built one at a time, each tier repeats the same work: a new `can_see_*`
function, a new id column on every content table, a new scope enum, a new set
of screens. Three more times.

**Owner's decision: generalise containment and visibility, keep authority per
tier.**

> *"Think of how a halqa and a circle communicate — the same way an ilaqa and a
> halqa will. It is a ladder; the frame is the same but a step higher."*

---

## ⚠️ What this is NOT

HALQA.md rejected a recursive `org_units` table with `parent_id` and arbitrary
depth, on the grounds that *"anonymous nodes would lose the names the domain is
expressed in and buy nothing, because the difficulty is the differing
authority, not the recursion."*

**That objection stands and this design honours it.** No table is replaced.
`halqas`, `circles`, `bazms`, `pockets` and `ilaqas` keep their names, their
columns and their meaning. A Nazim is still a Nazim.

What is generalised is the **walk** over links that already exist:

```
halqas.ilaqa_id     circles.halqa_id     bazms.halqa_id
pockets.circle_id   pockets.bazm_id      pockets.halqa_id
```

Every unit table already carries a uniform parent link. The tree is already
there; nothing reads it as one.

---

## 1. The shape, declared once

```sql
CREATE TABLE unit_kinds (
  kind        text PRIMARY KEY,   -- 'zone','ilaqa','halqa','circle','bazm','pocket'
  depth       int  NOT NULL,      -- 0 at the top; orders the ladder
  parent_kind text REFERENCES unit_kinds(kind)
);
```

One row per tier. **Adding Zone becomes a row, a table, a FK and a role** —
not a sweep through 46 policies.

```sql
unit_parent(p_kind text, p_id uuid) RETURNS (kind text, id uuid)
-- a CASE over the existing FKs; the ONLY place the links are named

unit_ancestors(p_kind text, p_id uuid) RETURNS TABLE(kind text, id uuid)
-- recursive walk to the top, using unit_parent
```

⚠️ **`unit_parent` is the single point of truth about containment.** Every
other function in this design calls it. A new tier edits one CASE.

---

## 2. The seat

A person sits at exactly one unit. Today that is implied by which id column is
populated on `profiles` (`halqa_id` for a Nazim, `ilaqa_id` for a head).

```sql
my_seat() RETURNS (kind text, id uuid)
-- derived from role + the id column that role implies; no new column today
```

Kept derived rather than stored, because `profiles.halqa_id` is load-bearing in
46 seals and 35 functions and must not move. A Zone tier adds
`profiles.zone_id` and one branch here.

---

## 3. ⚠️ Visibility has two directions, and conflating them is the bug

This is the part most likely to be got wrong, so it is stated before any code.

**Downward — data.** Members, money, reports, rosters. Visible to your seat and
everything **below** it. A Nazim sees his halqa's; an ilaqa head sees every
halqa in his ilaqa; a zone head sees every ilaqa in his zone.

**Upward — announcements.** A wall post addressed to a tier is visible to that
tier and everything **below** it, which from the reader's side means: *the
post's unit is my seat or an ancestor of my seat.* An ilaqa announcement must
reach a halqa Nazim, and the ilaqa is above him.

```sql
is_at_or_below(p_kind, p_id, s_kind, s_id)  -- p is s, or p descends from s
can_see_halqa(h)      → is_at_or_below('halqa', h, my_seat())
can_see_unit(k, i)    → is_at_or_below(k, i, my_seat())        -- data, downward
                     OR is_at_or_below(my_seat(), k, i)        -- notices, upward
```

`can_see_halqa` keeps its name and signature. **All 46 seals are untouched** —
only its body changes, from "my halqa" to "at or below my seat". That is the
whole reason it was made a single function in patch 158, and this is the change
it was made for.

---

## 4. Content above a halqa

Existing content carries `halqa_id`, because circles, members and money all
belong to a halqa. Content belonging to a tier **above** a halqa needs to say
which:

```sql
ALTER TABLE wall_posts ADD COLUMN unit_kind text, ADD COLUMN unit_id uuid;
ALTER TABLE programs   ADD COLUMN unit_kind text, ADD COLUMN unit_id uuid;
```

Seal for those two tables becomes:

```sql
USING (can_see_halqa(halqa_id) OR can_see_unit(unit_kind, unit_id))
```

⚠️ **The carve-out goes in 156's sealing loop**, where `audit_log` and
`profiles` already have theirs. A hand-edited policy would be silently
overwritten by the next re-seal — which is how this kind of fix rots.

⚠️ **Two columns, not one per tier.** `ilaqa_id`, then `zone_id`, then
`karachi_id` on every content table is the repetition this document exists to
stop.

---

## 5. Authority stays per tier, and stays explicit

Nothing here decides what anyone may **do**. Those remain what they are:

- `is_nazim_of(halqa)` — that halqa's Nazim, or a head standing in a vacancy
- `may_appoint_nazims()` — the head if one exists, else the Nazim
- the seat mechanism in the Ilaqa tier spec

A generalised permission model driven by depth is **deliberately not built**.
The tiers genuinely differ in what they may do, which is HALQA.md's point and
remains correct.

---

## 6. What Zone then costs

Measured against this foundation, adding the Zone tier is:

| | |
|---|---|
| a `zones` table | 1 |
| `ilaqas.zone_id` | 1 column |
| `unit_kinds` row | 1 |
| `unit_parent` branch | 1 CASE arm |
| `profiles.zone_id` + `my_seat()` branch | 1 each |
| role `nazim_zone` | 1 CHECK widened |
| policies touched | **0** |
| content tables touched | **0** |
| screens | its own, plus the seat mechanism it inherits |

Against roughly the same list **plus 46 policies and every content table** if
each tier is built bespoke.

---

## 7. Testing

- **The walk**, directly: a pocket's ancestors are its circle, its halqa, its
  ilaqa, its zone, in that order.
- **Downward visibility**, with a second tenant, extending patch 167: a Nazim
  sees his halqa only; an ilaqa head sees every halqa in his ilaqa and none
  outside it.
- **Upward visibility**: a halqa Nazim sees an ilaqa announcement; a Nazim in
  a different ilaqa does not.
- **⚠️ The direction is not confused**: an ilaqa head must NOT see another
  ilaqa's wall post, and a member must NOT see his halqa's private data
  through the announcement path.
- **`can_see_halqa` still answers exactly as before for a Nazim**, since 46
  seals depend on it. A characterisation test of the old behaviour, run against
  the new body.
- **The seal survives a re-run of 156** with the carve-out in place.

---

## 8. Sub-projects, and the order

This grew past one piece of work. Decomposed, with dependencies:

| # | piece | depends on | note |
|---|---|---|---|
| A | **`org` → `halqa` rename** | — | free today: 0 live rows |
| B | **The seat** (acting Nazim) | — | the owner's original request |
| C | **The unit tree** | — | this document; the foundation |
| D | Ilaqa screens | C | the tier spec |
| E | Ilaqa wall + forwarding | C | |
| F | Budget ceilings + overspend reporting | C | recorded, never refused |
| G | Ilaqa programmes + per-halqa turnout | C | |
| H | Sealed halqa standings | — | |
| I | Zone tier | C | cheap after C |
| J | Nazim-e-Karachi tier | C, I | cheap after C |

**Recommended order: A, B, then C.** A and B are independent, small, and
shippable without any of this. C is the foundation and deserves its own care;
everything from D onward is comparatively mechanical once it exists.
