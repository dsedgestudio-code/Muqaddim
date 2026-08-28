# BUILD_08 — Bazm In-Charge Dashboard + Screens

Prerequisites: BUILD_00-05 complete.
Reference: 05_SCREENS_ROOFKA.md (Bazm IC section).

## What Bazm IC Can Do
- Manage ALL pockets (all members, programs, expenses, Rudad)
- Add members to any pocket (directly — no join request)
- Assign members to specific pockets
- Review pocket expenses before they go to Finance
- Submit Bazm summary Rudad (auto-aggregated from pocket data)
- Initiate pocket-to-circle promotions (Circle IC must accept)
- Post to pocket walls (read only — can read any pocket wall, not post)
- See pocket wall via drill-down (read-only)
- Assign ceremonial titles to pocket members

## What Bazm IC CANNOT Do
- Manage circle members or circle programs (parallel track — zero interaction)
- Approve circle join requests
- Submit circle Rudad
- See Finance screens (unless also assigned Finance role — which can't happen)
- Assign system roles

## Bottom Nav (5 tabs)
1. Dashboard
2. Pockets — all pockets, grouped by circle (geographic display)
3. Expenses — review pocket expenses
4. Rudad — Bazm summary Rudad
5. More — Add Member, Pocket-to-Circle, Utilities, Logout

## bazm_dashboard.dart
- HeroCard: "Assalamu Alaikum, [Name]"
  Stat 1: Total pocket members
  Stat 2: Total pockets
- CockpitGrid (4 cards): Total Pockets, Total Members, Pending Expenses, Rudad Due
- "POCKETS AT A GLANCE" — scrollable list grouped by circle
  Each pocket row: name, member count, IC name, programs this month
  Tap → BazmPocketDetail
- "PENDING EXPENSE REVIEW" — expenses submitted by pocket ICs awaiting Bazm review

## bazm_pockets_screen.dart
- All pockets grouped by circle (geographic grouping for display only)
- Each group header: circle name
- Each pocket: name, member count, IC name, last program date
- Tap → BazmPocketDetail
- FAB: + Add Pocket

## bazm_pocket_detail.dart
- Pocket name, IC name, member count
- Tabs: Members | Programs | Wall (read-only) | Expenses
- Members tab: full member list, [Add Member] FAB
- Programs tab: programs logged by this pocket's IC
- Wall tab: read-only view of pocket wall
- Expenses tab: expenses logged, [Review] → mark as submitted_to_finance=TRUE

## add_pocket_member_screen.dart
Fields:
- Full Name (required)
- Phone (optional)
- Address (optional)
- Pocket picker (dropdown of all pockets)
- "Has app account?" toggle
  If yes: email field (used as dormant credentials)
  If no: dormant_email generated automatically
- [Add Member] → inserts into org_members (member_type='pocket', profile_id=NULL if no account)
Lottie success animation on save.

## bazm_expense_review.dart
- List of pocket expenses where submitted_to_finance=FALSE
- Each expense: pocket name, IC name, amount, description, date
- [Review + Send to Finance] button → sets submitted_to_finance=TRUE, submitted_at=NOW()
- After submission: expense disappears from this list (Finance now sees it)

## Pocket-to-Circle Promotion Flow
- From pocket member detail → [Promote to Circle] button
- Circle picker → selects which circle
- Creates pocket_to_circle_request record
- Circle IC gets notified → can Accept or Reject
- On Accept: org_member.member_type changes to 'circle', circle_id set, pocket_id cleared

## Acceptance Criteria
- [ ] Bazm IC sees ALL pockets — not just their circle's pockets
- [ ] Pocket grouping by circle is display-only — no authority implication in UI
- [ ] Adding member with profile_id=NULL works — no crash
- [ ] Expense review correctly sets submitted_to_finance=TRUE
- [ ] Bazm IC wall view is read-only — no post button
