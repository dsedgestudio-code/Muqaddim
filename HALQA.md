# Halqa — turning Muqaddim into a multi-tenant app

Agreed with the owner, 2026-09-07, before any of it was built. This is the
contract the implementation is checked against; where the code and this file
disagree, one of them is wrong and it has to be decided rather than guessed.

## The vocabulary

| Term | Meaning |
|---|---|
| **Halqa** (حلقہ) | The zone one Nazim runs. What the app calls "the organisation" today. **The tenant.** |
| **Ilaqa** (علاقہ) | The region. Contains several halqas. |
| **Nazim** | Head of one halqa. Becomes a RANK, not a seat — see below. |
| **Nazim-e-Ilaqa** (ناظم علاقہ) | Head of the region, a tier above the Nazims. |

The owner's own framing: the Ilaqa is a table name, a halqa is a row in it.

## The one fact that shapes everything

`is_nazim()` is `role = 'nazim' AND is_active`, with **no tenant scoping at
all**, and it is relied on by **88 RLS policies and 24 functions**. There is no
column above `circle` anywhere — all 34 scope columns in the schema are
`bazm_id`, `circle_id` or `pocket_id`.

So single-tenancy is not an assumption in one place. **It is the meaning of
`is_nazim()`**, spread across 112 objects. The moment a second Nazim exists,
every one of those policies hands him the first Nazim's members, finances,
Rudads and walls.

That is why the work is staged with sealing first, and why stage 1 is the
dangerous one: a mistake there is a data-isolation failure, not a cosmetic bug.

## Rank and seat

⚠️ **This mirrors a pattern the app already has**, which is the reason it fits.
Today `role = 'roofka'` is a RANK and `is_circle_incharge` + `circle_id` is an
ASSIGNMENT, and `assign_role` refuses a responsibility to anyone who is not a
Rufqa first.

The same split now applies one tier up:

- `role = 'nazim'` is a **rank**, held until removed.
- Running a halqa is a **seat**, held separately.
- An **unassigned Nazim** holds the rank and no halqa.

`assign_role` already accepts `role IN ('roofka','nazim')` as eligible to
receive a responsibility, so an unassigned Nazim can be given a circle without
changing that rule.

## What a halqa contains

**Everything except the library.** A halqa is a full copy: its own circles, pockets, bazm, Finance
Rufqa, Library Rufqa, wall, budgets, Rudad cycle, leaderboard, crowning and
medals. Two halqas means two of every office.

**Sealed.** `is_nazim()` becomes `is_nazim_of(halqa)`. A Nazim cannot tell
another halqa exists. Only the Nazim-e-Ilaqa sees across.

A halqa **has a name and a picture**, both set by its Nazim — the same
treatment circles got in patch 126. Shown in headers and on the Ilaqa's board.

**Halqa one is PAPOSH** — the organisation that exists today. Confirmed by the
sitting Nazim's own address, `nazimpaposh@gmail.com`.

### The library is the one exception

The **catalogue is shared** across every halqa: one list of titles, anyone may
add to it. But **each halqa holds its own copies and its own loans**, so "three
available" is a per-halqa figure and a librarian only ever sees his own halqa's
readers.

⚠️ `books.total_copies` IS A COLUMN ON THE SHARED TABLE TODAY, so stock has to
move out of `books` into a per-halqa table and `books_availability` has to be
rebuilt on it. This is the one place the decision costs real schema work rather
than a scope column.

### Prayer times stay global

**An Ilaqa is based in one city**, so every halqa in it shares coordinates.
`org_settings` is untouched — no per-halqa latitude, longitude, timezone or
prayer clock.

## Standings

⚠️ **THE PERIODS STAY GLOBAL.** One 10-day cycle for the whole region;
`leaderboard_seasons` is untouched. Only the STANDINGS are per halqa. Each
halqa ranks its own circles, pockets and members and crowns its own champion,
on the same clock as everybody else.

**Plus a fourth board, visible only to the Nazim-e-Ilaqa, ranking the halqas
against each other** — so the region has a crowning of its own without breaking
the seal between Nazims.

A halqa is scored on the **average** of its circles, not the sum: twelve
circles must not outrank three merely for being more numerous.

## Rudad

⚠️ **NO NAZIM → ILAQA RUDAD. DEFERRED.** The Nazim does not file a yearly
report upward, because the tier to receive it does not exist yet. When it does,
the app gets updated.

The existing system — circle, pocket and Bazm In-Charges filing to their
Nazim — is **unchanged**, and becomes per halqa like everything else.

## The insignia

⚠️ **The seat's mark, not the rank's.** Only the man actually running a halqa
wears the shield. A Nazim by rank holding no seat does not, and it returns the
moment he takes one.

This is a correction the owner made mid-discussion and it matters: the "still
here" case leaves a rank-holding ex-Nazim inside a halqa somebody else now
runs, and marking both would have put two shields in one halqa with nothing to
say which was in charge.

Practically: `nazim_id()` (patch 152) stays exactly as built and becomes
halqa-scoped. Nothing already shipped is thrown away.

## The two actions

In the Nazim's More section — **until the Ilaqa exists, at which point
appointing moves up to him**.

### 1. Add a new Nazim

Creates the account outright from a name and email — the app makes the login
rather than requiring the person to register first. Founds a **new, empty,
named halqa**. No circles, no pockets, no members, no money. Everything that
exists stays with halqa one.

The owner also wants the ability to **create an account for someone else
manually**, as a general capability rather than only inside this flow.

### 2. Hand over my seat

To **any Rufqa in his own halqa, or any unassigned Nazim in the region**. The
recipient gains the Nazim rank and the seat. The outgoing man keeps the rank
and becomes **unassigned**.

## The unassigned Nazim's next login

A new waiting screen asks: **still in this halqa, or have you been shifted?**

- **Still here** → he joins that halqa as a Rufqa under the new Nazim. He keeps
  the Nazim rank on his record but holds no seat, and wears no shield.
- **Shifted** → the app **founds him a new halqa from zero**, named by him.

⚠️ **That second halqa is what creates the Ilaqa.** The first handover in a
single-halqa organisation is therefore self-resolving: nobody needs to exist
above him to place him. This answers the only real gap in the model.

## The Nazim-e-Ilaqa

**Born automatically the moment a second halqa exists, by either route** — a
Nazim adding one, or a shifted ex-Nazim founding his own.

Can:
- see a region dashboard and the halqa board
- appoint and remove Nazims
- assign an unassigned Nazim into a halqa, **displacing** the sitting one, the
  same way `assign_role` already transfers a Circle In-Charge

A halqa **can be left vacant** — removal and displacement do not require a
successor, unlike handover. While vacant, **the Nazim-e-Ilaqa acts in the
seat**. Members, circles and money are untouched.

⚠️ **Generated once and shown once, ON SCREEN.** A strong random password
displayed a single time for the owner to record. Not a fixed known credential:
this account reads every halqa and appoints every Nazim, and a memorable
password on it would live in the repo, the database and every conversation
about it.

⚠️ **NOT EMAILED, AND THAT IS A DELIBERATE DEPARTURE FROM WHAT WAS ASKED.** The
owner wanted it sent to `farooqzafar2007@gmail.com`. The app cannot send mail —
no provider, no Edge Function — and the two ways to get one were new
infrastructure plus an API key, or Supabase's auth mail, which delivers a LINK
rather than a password. Owner chose on-screen only.

⚠️ **SO THERE IS NO SECOND CHANCE.** Close that screen without writing the
password down and the account has to be recreated. Whatever shows it must say
so on the screen itself, not only in this file.

## Joining a halqa

A new member **picks his halqa first, then a circle inside it** — registration
gains one step ahead of the circle picker.

⚠️ This is the only way a stranger reaches the right place unaided, and it
means **every halqa's name is public to anyone who opens the app**. That is the
accepted cost of leaving registration open.

## How it is built — three stages

**Stage 1 · Seal it, with one halqa.** Add the halqa table and a halqa id to
every scoped table, backfill everything that exists into halqa one, and
re-derive all 88 policies and 24 functions against `is_nazim_of(halqa)`.

⚠️ **Nothing user-visible changes.** With exactly one halqa the app must behave
EXACTLY as it does today — every screen, every figure, every permission. Any
difference at all is a bug, which is what makes this stage verifiable on its
own and why it goes first. The whole integration suite and the seven-role
walkthrough are the check.

**Stage 2 · The two actions.** Founding a halqa, adding a Nazim, handing over,
and the new waiting screen.

**Stage 3 · The region.** The Nazim-e-Ilaqa role, his dashboard, the halqa
board, and appointments moving up to him.

## Still open

- Whether the Ilaqa's own seat can be handed over, and to whom.
- What removing a halqa means, if it is possible at all.
- Which halqa a **guest** belongs to — a guest has no circle by definition.

## Where a new tier is added

⚠️ **ONE FUNCTION, `can_see_halqa(halqa_id)`.** Every one of the 43 restrictive
seals asks it and nothing else. It currently answers "your own halqa, and
nothing else".

Stage 3's Nazim-e-Ilaqa widens it to also admit the halqas in his own ilaqa. A
**Zone** — a collection of ilaqas, which the owner raised as a hypothetical —
would add one more hop to the same expression.

Neither needs a policy, a table or a column to change.

### Why this was worth doing before stage 3 rather than during it

RESTRICTIVE policies are combined with **AND**, so no permissive policy can let
anybody past them. The Nazim-e-Ilaqa would have been blocked by all 43 whatever
he was granted — meaning stage 3 had to rewrite every one of them regardless.
Naming the question once turns that into a single function body.

The Zone is a side effect. The change pays for itself on the Ilaqa alone.

### What was deliberately not built

A recursive `org_units` table with `parent_id` and arbitrary depth. The tiers
differ in BEHAVIOUR, not depth — a Nazim runs a halqa, a Nazim-e-Ilaqa oversees
several and appoints their Nazims, and they have different powers and different
screens. Anonymous nodes would lose the names the domain is expressed in and
buy nothing, because the difficulty is the differing authority, not the
recursion.

## Stage 2, as built — the decisions the design left open

### The seat is not a column

`halqas.nazim_id` was the obvious implementation and was deliberately not
built. The seat is already `(role = 'nazim', halqa_id = X)` — the exact pair
`is_nazim_of()` has asked since patch 153 and the pair all 71 sealed policies
were rewritten against. A second copy in `halqas.nazim_id` is one more thing to
keep true on every handover, and the two disagree the first time one write of a
pair fails.

⚠️ What it needed instead was the constraint that MAKES it a seat:
`profiles_one_nazim_per_halqa`, a partial unique index. Without it "who runs
this halqa" has two answers and `nazim_id()` picks the older by luck.

### "Still here" costs him the rank

The design said both "joins that halqa as a Rufqa" and "keeps the Nazim rank on
his record". **Both cannot hold.** A rank-holding Nazim inside a halqa somebody
else runs is a second `role = 'nazim'` there, which the index forbids and which
`is_nazim_of()` would read as authority over his successor's data.

The seal wins: he becomes a Rufqa. Nothing visible changes for him either way —
the shield was already the seat's, not the rank's.

### The account is created by an ordinary sign-up

Creating a login for someone else is normally an admin-API job, and the admin
API needs the service_role key, which must never sit inside an installed app.
So the app signs the new man up the way a stranger would — a capability
registration already gives away — on a **throwaway `SupabaseClient`**.

⚠️ NOT ON THE APP'S OWN CLIENT: `signUp` REPLACES the calling client's session,
so the Nazim would tap "Add Nazim" and find himself signed in as the man he had
just created. A second client has its own GoTrue instance and no persistence
(supabase_flutter is what writes sessions to disk, and this instance is not
it), so the new session lives for one method call and is discarded.

The password is `Random.secure()`, 16 characters, returned and never stored.

### `halqa_id` is a privilege field now

Patch 153 added the column that decides which organisation you are in, and did
not add it to `profiles_guard_privileges` — the backstop that says role, the
In-Charge flags and the scope columns move only through a role function.
Nothing could reach it (the column grant is `(full_name, phone, avatar_url)`),
but that is one layer where the design called for two. 159 names it.

### One statement, not two

`settle_seat`'s "still here" branch sets role and halqa in a SINGLE `UPDATE`,
and neither order works split:

- halqa first → for one statement he is a Nazim in a halqa that already has
  one, and the unique index rejects it.
- rank first → becoming a Rufqa fires `trg_sync_roofka_into_zaati`, which
  inserts his `finance_members` row whose `halqa_id` DEFAULTs to
  `my_halqa_id()` — still NULL at that point. The row is born outside every
  halqa, sealed from everyone including him.

### Still open after stage 2

- Whether the Ilaqa's own seat can be handed over, and to whom.
- What removing a halqa means, if it is possible at all.
- Which halqa a **guest** belongs to.
- Registration still has no halqa picker — a new member lands with a NULL
  halqa. Stage 3 or a patch of its own.
- The library stock split (`books.total_copies` → per-halqa) is untouched.
- **No Nazim-e-Ilaqa account is created when a second halqa appears.** That is
  stage 3, and until it lands two halqas coexist with nobody above them —
  sealed from each other, so nothing leaks, but the region has no head.

## The picker was not a step in a flow — it was the door

⚠️ **REGISTRATION WAS DEAD END TO END BETWEEN PATCHES 156 AND 160**, and
nothing in the app or the test suite said so. Measured live:

```
circles visible to a fresh registration: 0
halqas visible to a fresh registration:  1
join request INSERT: REFUSED — new row violates row-level security
  policy "halqa_seal" for table "circle_join_requests"
```

`handle_new_user()` creates a profile with no halqa, correctly — a stranger has
not said which one he is joining. Then the seal refused him every row in the
app, because `can_see_halqa(NULL)` is false for everything.

Two things hid it. Every one of the seven walkthrough accounts was backfilled
into Paposh by 154, so all seven roles stayed green; the only person this broke
is one who did not exist when it was written. And a RESTRICTIVE policy with a
`USING` clause and no `WITH CHECK` **uses `USING` as the INSERT check**, so the
failure was a hard refusal rather than a quiet empty list — which is the only
reason it was found at all.

The fix is what the design already asked for. "A new member picks his halqa
first, then a circle inside it" reads like an ordering preference and is
actually structural: **until he has a halqa there is no circle for him to see.**

The router enforces it in ONE place — `/onboarding/circle` with a null halqa
redirects to `/onboarding/halqa` — rather than at the three buttons that lead
there, because the fourth one somebody adds later would otherwise be broken
again.

### And a guest's halqa is answered by the same change

Previously open in this file. The picker sits before the three doors, so a
guest belongs to the halqa he picked on the way in — the only answer that lets
him see anything at all.

## The definer functions 157 never looked at

⚠️ **157 CHOSE ITS 23 FUNCTIONS BY GREPPING FOR `is_nazim()`.** That found
every function whose problem was AUTHORITY and none whose problem is
VISIBILITY — a definer function that merely SELECTs has no guard to substitute
and so was invisible to the sweep, while still bypassing all 43 seals.

The re-audit asked a different question: every definer function `authenticated`
may EXECUTE, that reads a table carrying `halqa_id`, whose body never says the
word. 46 candidates, most of them false positives that scope by `auth.uid()` or
`my_circle_id()`. **Sixteen did not**, and they were the whole of the app's
leaderboard (circles, pockets, members, decorations, standing detail, Bazm
trend), the nudge audience, the weekly challenge, the month-close state, the
medal counts and the member standing detail.

`leaderboard_circles()` is the clearest: it joined standings to circles,
filtered on season and board, and stopped — every circle of every halqa to
every member, through the Leaderboard tab patch 148 opened to all seven roles.

Two were found only by reading the bodies after the audit, not by the audit:

- `request_budget_extension` notified `profiles WHERE role = 'nazim'` — every
  Nazim in the region, with a circle's name and an amount. **The audit flagged
  it for what it READ; the damage was what it WROTE.**
- `month_is_closed` had no halqa, so one halqa's Finance closing December would
  have frozen writes in every other halqa through `guard_closed_month`.

### The lesson worth keeping

An audit's *criterion* is the thing to doubt. 157's was reasonable, ran
cleanly, reported success, and left a whole class untouched — because the
question it asked could not see them. Patch 161 fails loudly when an anchor
string is not found, for the same reason: a `replace()` that matches nothing
returns the original and `CREATE OR REPLACE` then reports success on an
unchanged, still-leaking function.

## Stage 3, as built

### He gets one screen, and that is the design

HALQA.md gives the Nazim-e-Ilaqa "a region dashboard and the halqa board". It
does not give him a licence to browse another Nazim's members one by one, and
**the database agrees**: passing a restrictive seal only means the permissive
policies get their turn, and those are written around circles, pockets and
departments he does not belong to. Everything on his screen comes from
`ilaqa_halqa_board()`, a definer function.

So he has no bottom nav. Five tabs over one board would be four tabs of empty
lists — how a role gets shipped that looks broken rather than narrow.

### The vacancy branch

`is_nazim_of()` gained one clause: the head runs a halqa in his own region that
has **no seated Nazim**. Without it, a vacant halqa is a halqa nobody can run —
its members, money and Rudad cycle carry on and no account on earth can act on
them. It is the narrowest widening available (his region only, vacancy only)
and it goes false the instant somebody is placed.

⚠️ It widens 71 policies at once, which is exactly why they all ask one
predicate.

### "Appointing moves up" means the Nazim loses it

Two people able to found halqas in a region with a head is not a transition, it
is two policies. `may_appoint_nazims()` answers which world the caller is in,
and **the app asks the database** rather than inferring from the profile —
nothing on a Nazim's own row says whether a region head now exists.

Handing over your own seat does **not** move. That is a man resigning his
office to a successor he names, not appointing.

### The `NOT can_see_halqa(x)` bug

Latent since 158. `p_halqa = my_halqa_id()` is NULL — not FALSE — whenever the
CALLER has no halqa: every unassigned Nazim, every fresh registration, and the
region head. Nothing leaked (a restrictive policy treats NULL as a refusal),
but any caller NEGATING it got NULL, which an `IF` reads as false. A check
written to prove a halqa is invisible quietly reported that it was not.
`COALESCE(..., FALSE)` now.

### Still open

- Whether the Ilaqa's own seat can be handed over, and to whom.
- What removing a halqa means, if it is possible at all.
- The library stock split (`books.total_copies` → per-halqa) is untouched.
- The Ilaqa has no Rudad — deferred by the original design, and the tier that
  would receive one now exists.
