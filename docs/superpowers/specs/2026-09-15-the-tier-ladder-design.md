# The tier ladder — design

**Status:** current. Supersedes `2026-09-15-the-unit-tree-design.md` and
`2026-09-15-the-region-head-acts-design.md`, both written before zones,
committees, and the four problems in §7.
**Date:** 2026-09-15

---

## 1. The organisation

One figure, repeated. At every rung: a set of **children**, plus a **grouping
node** holding **projects** that belong to that rung.

```
ZONE                            ← the top. Karachi is dropped: too unclear.
 ├─ Ilaqa   ×n                     the zone's "circles"
 └─ committee group                run by the Zone head, NO in-charge
      └─ Committee ×n              ⚠️ assigned DOWN to an Ilaqa

ILAQA
 ├─ Halqa   ×n                     the ilaqa's "circles"
 └─ committee group                run by the Ilaqa head, NO in-charge
      └─ Committee ×n              ⚠️ NOT assigned to a Halqa

HALQA                           ← everything below here exists today
 ├─ Circle  ×n
 └─ Bazm                           has a Bazm In-Charge
      └─ Pocket  ×n                assigned to a Circle
```

⚠️ **The asymmetry is deliberate.** A pocket is assigned to a circle; a *zone*
committee is assigned to an ilaqa — the same relationship one rung up. An
*ilaqa* committee is assigned to nothing below: it serves the whole ilaqa.

⚠️ **The grouping node is a seat only at halqa level.** A Bazm has a Bazm
In-Charge. The ilaqa's and zone's committee groups are run by the head himself
and are containers for display. **Each committee, however, has its own lead** —
so a committee is a seat, and it can fall vacant.

---

## 2. Ancestry is denormalised, never walked

The owner's framing: *"the connecting part will be the Ilaqa ID… going one up,
the one thing that will matter is zone ID."*

```
halqas.ilaqa_id    exists
halqas.zone_id     NEW, denormalised
ilaqas.zone_id     NEW
```

⚠️ **Not a recursive walk.** `can_see_halqa()` is called by the seal on **46
tables**, on every read. A 5-level recursion behind that is how a data-heavy
app starts to hang — which the owner named as the thing he will not accept.
Depth is fixed, so ancestry is columns and the check is a flat equality,
indexable, and `STABLE` so the planner evaluates it once per statement rather
than once per row (which patch 158 already depends on).

**Reshuffles happen rarely but do happen**, so a trigger cascades `zone_id` and
`ilaqa_id` downward when a unit is moved. Cheap now, painful to retrofit.

---

## 3. Visibility — two directions, and conflating them is the bug

**Downward — data.** Members, money, reports. Visible to your seat and
everything below it.

**Upward — notices.** A wall post addressed to a tier is visible to that tier
and everything below, which from the reader's side means *the post's unit is my
seat or an ancestor of it.* An ilaqa announcement must reach a Nazim below it.

```sql
can_see_halqa(h)   -- keeps its NAME and SIGNATURE; only the body changes,
                   -- so all 46 seals are untouched. This is exactly what
                   -- patch 158 made it a single function for.
```

⚠️ **The tenant seat is the halqa, for everyone below halqa level.** A member's
seat is not their circle — if it were, `can_see_halqa` would hide their own
halqa's data from them. Circle scoping is done by *permissive* policies, not by
the seal. The seal is tenancy; permissive policies are role.

---

## 4. The seat — standing in for a vacancy

A head sits in a vacant child seat and **becomes** that child's head entirely.
Not a visiting admin: the substitute.

```sql
profiles.assumed_seat_kind text,  profiles.assumed_seat_id uuid   -- guarded
take_seat(kind, id)   -- head of the parent + child is vacant + one hop
leave_seat()
```

- **One hop, no chaining.** Zone head → vacant Ilaqa. Ilaqa head → vacant
  Halqa. Ilaqa/Zone head → a headless Committee.
- **⚠️ It NARROWS, it does not widen.** While holding Golimar's seat he sees
  Golimar and only Golimar. Otherwise a screen titled "Acting as Nazim —
  Golimar" would show the region's numbers. `my_seat()` returns the assumed
  seat when one is held, the tenant seat otherwise.
- **⚠️ NOT at the circle rung** — see §7, problem 1.
- The seat does not survive a launch: `main()` calls `leave_seat()` before the
  router reads the profile.
- **Safety is inherited**: writes stay gated on `is_nazim_of()`, which already
  requires the child to be vacant. The grant evaporates the moment a head is
  appointed. No new security code.
- `settle_seat()` and `assign_nazim_to_halqa()` clear any seat claim on the
  unit they fill.

---

## 5. Committees

A committee is the pocket-equivalent above halqa level: **roster, own wall,
programmes and attendance, own budget, own lead.**

⚠️ **This is the first thing in Muqaddim that does not belong to a halqa**, and
the reason the tree must exist before it. Its roster is **both**:
- members drawn from different halqas in the ilaqa — the first cross-tenant
  roster; and
- volunteers belonging to no halqa at all — people the tenant model has no
  place for today.

A zone committee is **instantiated per ilaqa**: the zone defines it, each ilaqa
runs its own with its own roster and lead.

---

## 6. `org` means *halqa*

`wall_type` and `programs.scope` carry `'org'` for what the UI calls "Jamiat" —
a name one rung off since the beginning.

```
live rows using 'org'   wall_posts 0 · programs 0 · tasks 0
policies 2 · functions 1 · Dart references 16
```

**Nothing to migrate.** Free today, dearer every week.

---

## 7. The four problems found, and their resolutions

**1 · The circle rung is a no-op.** Eight policies admit a Circle In-Charge but
not a Nazim; seven are SELECT, and `approve_join_request()` already admits the
Nazim. A Nazim already holds write authority over his circles through 73
`is_nazim_of()` policies. **Resolution: the seat starts at Halqa.** Building
that rung is a mechanism for zero authority.

**2 · ⚠️ 22 functions are hard-wired, not scoped.** All `SECURITY DEFINER`, all
using `= my_halqa_id()`, so all return **empty** above a halqa. Screens would
render perfectly and show nothing. **Resolution: a judgement per function** —
roughly 14 mean *"a halqa I may see"* and become `can_see_halqa(halqa_id)`,
working at every tier for free; roughly 8 mean *"my halqa exactly"* and must
stay strict (`hand_over_seat` acts on your own seat, never one you can view).
Getting one wrong is a cross-halqa leak.

**3 · Acting had to narrow.** Resolved in §4.

**4 · `is_nazim()` over-grant.** Returning true while holding a seat also hands
the holder the 8 global-table policies — `books`, `expense_categories`,
`donation_types`, `org_settings` — which are shared across every halqa. Under
the narrowing model these are gated on the tenant seat, not on "is acting".

---

## 8. Phases

| # | phase | depends on | risk |
|---|---|---|---|
| 1 | `org` → `halqa` rename | — | low |
| 2 | `zones` table, `zone_id` columns, backfill, cascade trigger | — | low |
| 3 | `can_see_halqa` widened; 167 re-run both directions | 2 | **medium** |
| 4 | The seat (§4) + banner + members' vacant header | 3 | low-med |
| 5 | The 22 functions, classified and changed | 3 | **medium** |
| 6 | `nazim_zone` role; Ilaqa and Zone tier screens | 3, 5 | medium |
| 7 | Committees | 3 | medium |
| 8 | Budget ceilings + overspend reporting | 6 | medium |
| 9 | Sealed standings; Ilaqa/Zone walls and programmes | 6, 7 | medium |

**1–4 are a coherent shippable slice**: the tree exists, isolation is proved,
and the owner's original feature works. **5 is what makes the tier screens show
data.** Nothing above 5 is safe to rush — a mistake there is silent and crosses
tenants.

---

## 9. Testing

Patch **167** is the instrument: a rehearsal that builds a second tenant, sweeps
every sealed table both ways, and rolls back. Extended here with:

- a second **zone** and **ilaqa**, proving the widened `can_see_halqa` both
  admits and refuses at each rung;
- the seat: a head may write in a vacant child, not in an occupied one, not
  outside his own subtree;
- the `settle_seat` race;
- a committee roster spanning two halqas, visible to the ilaqa and to neither
  halqa's neighbours;
- **a characterisation test of `can_see_halqa`'s old behaviour for a plain
  Nazim**, run against the new body — 46 seals depend on it being unchanged
  for him.
