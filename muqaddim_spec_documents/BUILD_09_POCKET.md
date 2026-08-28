# BUILD_09 — Pocket In-Charge Dashboard + Screens

Prerequisites: BUILD_00-07 complete.
Reference: 05_SCREENS_ROOFKA.md (Pocket IC section).

## What Pocket IC Can Do
- Manage their own pocket's members
- Log pocket programs
- Mark attendance (per program)
- Log pocket expenses → goes to Bazm IC for review first
- Submit pocket Rudad (خاکہ بزم ساتھی template)
- Post to pocket wall
- View pocket wall

## What Pocket IC CANNOT Do
- See other pockets
- See circle members or circle programs
- Approve join requests (pockets have none)
- Submit expenses directly to Finance (must go through Bazm IC review)
- See Finance or Library screens
- Assign any roles or titles

## Bottom Nav (5 tabs)
1. Dashboard
2. Members — pocket members
3. Programs — pocket programs + attendance
4. Rudad — submission + history
5. More — Expenses, Wall, Utilities, Logout

## pocket_dashboard.dart
- HeroCard: "Assalamu Alaikum, [Name]"
  Stat 1: Pocket member count
  Stat 2: Programs this month
- Quick actions: [Log Program] [Mark Attendance] [Submit Rudad] [Wall]
- "THIS MONTH'S PROGRAMS" — last 3 programs with attendance count
- "ATTENDANCE OVERVIEW" — streak leaders in pocket (rank + streak only, no Necki points)
- "ABSENT MEMBERS" — members who haven't attended last program (follow-up flag)

## pocket_members_screen.dart
- List of org_members WHERE pocket_id = my_pocket_id
- Each card: name, phone, streak badge, last attended
- Handle profile_id=NULL gracefully — show name without "has app account" indicator unless needed
- CSV Export
- FAB: + Add Member (only Bazm IC and Pocket IC can add — pocket IC sees simplified form)
- Tap → member detail (read-only for Pocket IC)

## pocket_programs_screen.dart
- List of programs for this pocket
- Each card: name, date, attendance / total members
- FAB: + Log Program
  Fields: Program Name, Date (today default), Notes
  On save: optimistic insert to Hive, sync to Supabase
  After save: prompt "Mark attendance now?" → AttendanceScreen

## attendance_screen.dart
- Program name + date header
- Scrollable list of all pocket members
- Each member row: name + checkbox (attended / absent)
- [Save Attendance] button → inserts attendance_records, triggers streak recalculation
- Offline: save to Hive, sync when online
- Lottie success on save

## pocket_expense_form.dart (bottom sheet)
- Amount (required)
- Description (required)
- Category picker
- Date (today default)
- Notes (optional)
- [Submit] → inserts with expense_source='pocket', submitted_to_finance=FALSE
  (Goes to Bazm IC for review — Pocket IC cannot send directly to Finance)

## pocket_wall_screen.dart
- Posts visible to: Nazim, Bazm IC (read-only), Pocket IC, and pocket members
- Pocket IC can post and read
- Post form: text only

## Acceptance Criteria
- [ ] Pocket IC sees ONLY their own pocket's members
- [ ] Pocket expenses insert with submitted_to_finance=FALSE
- [ ] Attendance saving works offline — Hive queue
- [ ] Member display handles profile_id=NULL without crash
- [ ] Pocket IC cannot access circle routes
