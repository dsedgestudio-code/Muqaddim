# BUILD_18 — Device test findings

Raised by the owner 2026-08-29, from the first real Android build. **41 distinct
items.** Nothing here was found by a test, an audit or an analyzer — it took a
person using the app on a phone.

> **Status: TRIAGED, NOT STARTED.** Numbers are stable; refer to items by them.
> Owner's instruction was "do not assume, just ask" — the open questions are in
> §Q at the end and several items cannot be started until they are answered.

---

## A. ONE ROOT CAUSE — nothing refreshes  ⚠️ FIX FIRST

| # | Reported |
|---|---|
| 1 | Have to reopen the app every time to add a new member |
| 6 | For every update, have to reload the app itself |

**Diagnosed.** `members_provider`'s write methods call `ref.invalidateSelf()`,
which refreshes `membersNotifierProvider` — the base list. But no screen reads
that. They read `myCircleMembersProvider`, `myPocketMemberListProvider`,
`orgMemberForProfileProvider`, `circleRosterCountProvider`, each a separate
provider that is never invalidated. So the write lands and the screen keeps
showing its cached answer until the app restarts.

⚠️ **This is almost certainly wider than members.** The same shape — a notifier
invalidating itself while the screens read derived providers — is worth
checking for every write path before fixing them one at a time. Item 41 (two
identical boxes) and item 3 may fall out of the same review.

---

## B. Permissions and roles — things possible that should not be

| # | Reported | First read |
|---|---|---|
| 8 | The Nazim can change other people's profile NAMES | A name is the person's own. `profiles` grants clients `(full_name, phone, avatar_url)` on their OWN row, so this must be going through a privileged path that should not offer it. |
| 10a | Anyone can edit anybody else's RSVP answer | `wall_rsvp_update` is `USING (user_id = auth.uid())`. If this is real on device, either the UI is offering somebody else's row or the policy is not what the file says. **Verify against the database first.** |
| 17 | Any Roufka is added straight into Zaati Aanat | |
| 28 | Org-wide search is available to most roles. Should be **Nazim only**; an In-Charge's search must be limited to their own circle. |
| 39 | The wall the Nazim controls offers its options to Roufka rather than to In-Charges |

## C. Missing rank management

| # | Reported |
|---|---|
| 2 | Cannot change a member to **Shaheen** |
| 4 | Pocket In-Charge has no profile management at all |

`org_members.rank` is `rufaqa | karkunan | shaheen | member` and is set ONLY at
creation, in `add_pocket_member_screen`. `set_member_rank` exists but is wired
only to `roofka`/`member` on `profiles` — a different thing. **There is no path
to change an existing member's rank.** The Rudad counts Shaheen separately, so
this is not cosmetic.

## D. Navigation and reach

| # | Reported |
|---|---|
| 11 | Honours does not open from the bottom nav |
| 12 | Member → More → Badges throws you to the home screen |
| 14 | Many screens have no back option |
| 33 | Cannot drill into the audit log |
| 32 | Org search results cannot be drilled into |
| 42 | Guest account: drill-down and linking wrongly wired |
| 9 | Library is missing from the Pocket In-Charge and Circle In-Charge sections |

⚠️ 11 and 12 are probably the same guard problem: `/member/honours` may be
failing `_isAllowed` and redirecting. Check the router before the screens.

## E. Wall and RSVP

| # | Reported |
|---|---|
| 10b | RSVP should read `[programme: name (4 coming)]`, and tapping it opens **who is coming and who is not** |
| 29 | The Nazim wants a wall view over the OTHER circles' walls — latest post per circle and how many replied — not his own |

## F. Finance

| # | Reported |
|---|---|
| 19 | Zakat must NOT be in the grand total |
| 20 | **Zakat is a cage.** Its own route; money goes in and is logged and does not leak into anything else |
| 21 | The generated statement must calculate Zakat separately |
| 16 | One Muawein can give Fund, Aanat or a Special Cause — a toggle to say which, filing it to the right place |
| 18 | Zakat name field should autofill from names already entered; no match means a plain add |
| 22 | When a month is closed, does it auto-refresh? It just shows a lock |
| 36 | Why is there a delete option after a month is closed? And how do I flag something "for the Nazim" when I AM the Nazim? |
| 25 | An overspend / credit-and-debit view, so going over budget is visible |
| 41 | The Bazm In-Charge dashboard shows two boxes for the same expense-review function |

⚠️ **19/20/21 are one decision, and it is a money model change.** `99e`
currently counts `zakat_transactions` into `finance_monthly_summary` and
`carry_forward_balance` as ordinary buckets. Caging Zakat means removing it
from both, and from `monthly_report_full`'s totals — the same class of change
as `105`, and the same double-count risk if done by halves.

## G. Library

| # | Reported |
|---|---|
| 13 | A physical book shows a warning instead of letting a member request it |
| 38 | "Available stock" should open an overview: how many PDFs, how many on the shelf, and counts |

Item 13 is BUILD_17 phase 3 (requests), already specced.

## H. Honours

| # | Reported |
|---|---|
| 15 | Redesign: leaderboard **on top**, with real colour, then the achievements below |
| 23 | The achievement repeat is STILL not fixed for the Nazim |

⚠️ **23 matters more than its size.** The per-user seen-key fix went in this
session but has NOT been verified on device — and if it is still repeating, the
diagnosis was wrong, not just the code. Get the reproduction before touching it.

## I. Prayer

| # | Reported |
|---|---|
| 31 | The prayer alarm carries from one person to ALL |
| 40 | The prayer tune does not ring, and cannot be changed |

⚠️ **31 is the most serious item on this list.** One person's alarm reaching
everybody means notification state is not scoped to the account. Treat it as a
privacy and correctness bug, not a settings bug.

## J. Attendance

| # | Reported |
|---|---|
| 3 | A newly added member appears under "missed a program" |
| 37 | What happens when attendance is saved and the programme has ended? Wants a toggle |

Item 3 has a clear cause worth checking first: `absentFromLastProgram` compares
the roster against who was marked, with no regard for whether the person JOINED
after that programme happened.

## K. Offline

| # | Reported |
|---|---|
| 7 | "You're offline — changes will sync when connected" shows while ONLINE |

⚠️ **I was wrong about this one.** It appeared in a Chrome screenshot earlier
and I set it aside as a web-only connectivity quirk not worth chasing. It is on
the device too, so it is real and it is mine to fix.

## L. Auth

| # | Reported |
|---|---|
| 35 | No password recovery. Wants forgot-password, OTP and magic link — all three |

## M. Guest

| # | Reported |
|---|---|
| 43 | Do not put the Islamic date on the guest dashboard as a card. Prayer and Qibla only — the date already shows in the header and lives in the More tab |

## N. Needs the owner to point at it

| # | Reported | What is missing |
|---|---|---|
| 26 | "Overflow" | Which screen |
| 27 | "Should be able to see what is what" | Which screen, and what distinction |
| 24 | "Don't know when I long press" | Whether this is "long-press is undiscoverable" or "long-press does nothing" |

---

## Q. OPEN QUESTIONS — asked, not assumed

1. **Order.** 41 items is several sessions. Which band first?
2. **Zakat (19/20/21).** Confirm the money model: Zakat leaves the balance and
   the carry-forward entirely, and appears on the statement as its own section.
3. **Items 24, 26, 27** — which screens.
4. **Item 23** — is the achievement repeat still happening on THIS build, or
   was that from before the fix?
