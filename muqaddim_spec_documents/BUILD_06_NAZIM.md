# BUILD_06 — Nazim Dashboard + Screens

Prerequisites: BUILD_00-05 complete.
Reference files from original spec: 04_SCREENS_NAZIM.md (detailed screen layouts).
Visual reference: design_ref_01.jpg (dark mode cockpit feel), design_ref_08.jpg (finance views).

## What Nazim Can Do (master summary)
- See everything. Full admin.
- Manage circles and their members (drill-down)
- Manage Bazm and all pockets (drill-down)
- See Roofka list (his direct reports) — NOT regular/pocket members
- Assign system roles via assign_role() function
- View all Finance data (read-only overlay)
- View all Library data (read-only overlay)
- Post announcements to all / circle / pocket
- Create tasks
- View audit log
- View org heatmap

## Key Rule
Nazim NEVER sees circle join requests. He approves people into circles by promoting them to Roofka from the circle drill-down screen. He does NOT have a "join requests" section anywhere.

## Bottom Nav (5 tabs)
1. Dashboard — cockpit grid
2. Circles — list of circles + drill-down
3. Bazm — all pockets grouped by circle
4. Members — Roofka list only
5. More — Finance, Library, Audit, Heatmap, Announcements, Tasks, Utilities, Logout

## nazim_dashboard.dart
- HeroCard: "Assalamu Alaikum, [Nazim Name]"
  Stat 1: Total Roofka count
  Stat 2: Total org members (across circles + pockets)
- CockpitGrid (6 cards): Circles, Pockets, Total Members, This Month Programs, Pending Rudad, Finance Balance
- Each cockpit card is tappable → navigates to that section
- "OVERDUE RUDAD" section — red — shows any Rudad not submitted for current month by any in-charge
- Announcements section — active announcements
- Staggered card animation on load

## nazim_circles_screen.dart
- List of all circles
- Each circle card: name, member count, Circle IC name, programs this month
- Tap → CircleDetailScreen
- FAB: + Add Circle

## circle_detail_screen.dart (Nazim view)
- Circle name, IC name
- Member list (circle Roofka members)
- Programs this month
- [Assign Circle IC] button
- [Add Member to Circle] — shows Roofka picker, promotes selected person
- Pocket list in this circle (read-only count view — no pocket authority)

## nazim_bazm_screen.dart
- All pockets, grouped by circle (geographic display only)
- Each pocket row: name, member count, Pocket IC name
- Tap → PocketDetailScreen (Nazim view — full visibility)
- [Assign Bazm IC] button
- [Add Pocket] button

## pocket_detail_screen.dart (Nazim view)
- Pocket name, Pocket IC name
- All pocket members (with or without app accounts)
- Programs this month
- [Assign Pocket IC] button
- [Add Member] button

## nazim_members_screen.dart
- Roofka list ONLY — not regular circle members, not pocket members
- Filter chips: All Roofka, Circle ICs, Bazm IC, Pocket ICs, Finance, Library
- Each row: name, role flags, circle/pocket
- CSV Export button
- Tap → profile detail + role assignment

## role_assignment_screen.dart
- Current role display
- Role picker: Circle IC, Bazm IC, Pocket IC, Finance, Library, General Roofka
- Circle/Pocket picker (shown when relevant)
- [Assign Role] button → calls assign_role() Supabase function
- Warning: "This will remove the current holder of this role"
- Confirmation dialog before executing

## heatmap_screen.dart
- Calendar heatmap of program activity across the org
- Month view — each day coloured by program count (0 = white, 5+ = colorNavy)
- Filter: All / Circle / Pocket
- Tap a day → see programs logged that day

## Acceptance Criteria
- [ ] Cockpit cards navigate to correct screens
- [ ] assign_role() called correctly — never direct profile update
- [ ] Nazim member list shows Roofka ONLY — no regular members
- [ ] No join request UI exists anywhere in Nazim screens
- [ ] Circle drill-down shows pocket list as read-only (name + count only)
