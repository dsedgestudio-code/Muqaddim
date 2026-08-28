# BUILD_07 — Circle In-Charge Dashboard + Screens

Prerequisites: BUILD_00-05 complete.
Reference: 05_SCREENS_ROOFKA.md (Circle IC section).

## What Circle IC Can Do
- Manage their own circle's members
- Log circle programs
- Mark attendance
- Approve/reject circle join requests
- Log circle expenses → goes directly to Finance
- Submit circle Rudad (سرکل کا خاکہ template)
- Post to circle wall
- Assign ceremonial titles to circle members
- See pocket list in their circle (name + count ONLY — read-only, no authority)
- Promote circle member to Roofka recommendation (Nazim approves)

## What Circle IC CANNOT Do
- See or manage any pocket members, programs, expenses, or Rudad
- Approve join requests for other circles
- Assign system roles
- See Finance or Library screens
- See join requests from pocket members (pockets have none)

## Bottom Nav (5 tabs)
1. Dashboard
2. Members — circle members + join requests
3. Programs — this circle's programs
4. Rudad — submission + history
5. More — Expenses, Wall, Utilities, Settings, Logout

## circle_dashboard.dart
- HeroCard: "Assalamu Alaikum, [Name]"
  Stat 1: Circle member count
  Stat 2: Programs this month
- Quick actions row: [Log Program] [Submit Rudad] [View Members] [Wall]
- "PENDING JOIN REQUESTS" section — red badge if any pending
  Each row: name, phone, [Approve] [Reject] buttons
- "THIS MONTH'S PROGRAMS" — last 3 programs
- "POCKET OVERVIEW" — read-only list: pocket names + member counts in this circle
  IMPORTANT: No drill-down into pocket members. Display only.

## circle_members_screen.dart
- List of circle members (org_members WHERE circle_id = my_circle_id AND member_type = 'circle')
- Filter chips: Active, Inactive
- Each member card: name, phone, streak badge, joined date
- CSV Export button
- FAB: opens Join Requests (same screen, bottom sheet)
- Tap member → member detail (read-only: name, contact, streak, attendance history, ceremonial titles)

## circle_join_requests_screen.dart
- Pending list: each row has name, phone, [Approve] [Reject]
- History: approved/rejected requests
- On Approve: insert into org_members (member_type='circle', circle_id=my_circle_id), update join_request status

## circle_programs_screen.dart
- List of programs logged by this circle
- Each card: program name, date, attendance count
- FAB: + Log Program → bottom sheet form
  Fields: Program Name (text), Date (picker, today default), Attendance count (number), Notes (optional)
  On save: optimistic UI, Lottie success, sync to Supabase

## rudad screens for Circle IC
See BUILD_13_RUDAD.md for full Rudad implementation.
Template: سرکل کا خاکہ

## circle_expense_form.dart (bottom sheet)
- Amount (required)
- Description (required)
- Category picker
- Date (today default)
- Notes (optional)
- [Submit] → inserts with expense_source='circle', submitted_to_finance=TRUE (circle expenses go directly to Finance)

## circle_wall_screen.dart
- Posts visible to: Nazim, Circle IC, and circle members
- Post card: author name, date, content
- FAB: + Post
- Post form: text only (no attachments in v1)

## Acceptance Criteria
- [ ] Circle IC sees ONLY their own circle's members — RLS enforced
- [ ] Pocket overview shows name + count ONLY — no member names
- [ ] Join requests visible to Circle IC only for their circle — not other circles
- [ ] Circle expenses set submitted_to_finance=TRUE automatically
- [ ] Programs save optimistically to Hive if offline
