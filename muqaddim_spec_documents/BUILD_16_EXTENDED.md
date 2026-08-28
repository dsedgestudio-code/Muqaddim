# BUILD_16 — Extended Features

Prerequisites: BUILD_00-15 complete.
Reference: 10_FEATURES_EXTENDED.md.

## Features Covered
1. Global search
2. Audit log (Nazim only)
3. Announcements system
4. Tasks system
5. Nazim nudges
6. Heatmap (already in BUILD_06 but detailed here)
7. Circle wall + Pocket wall (basics in role builds — realtime here)

## 1. Global Search

search_provider.dart already set up in BUILD_03.

Search covers (scoped by role):
- Members (by name, phone)
- Programs (by name, date)
- Books (by title, author) — Library Roofka only
- Donations (by donor name) — Finance Roofka only

Search screen (accessible from More tab or AppBar search icon):
- Search field at top
- Results grouped by type
- Each result tappable → navigates to relevant screen
- No results: EmptyState with empty_members.svg

## 2. Audit Log (Nazim only)

- Accessible from Nazim's More tab
- List of all audit_log entries, newest first
- Filter: All / Role Changes / Expense Submissions / Login Events
- Each entry: actor name, action, target, date/time
- Read-only — no delete

## 3. Announcements

Post: Nazim, Circle IC (own circle), Bazm IC (own pockets)
Read: based on target field

Announcements appear:
- On member dashboard (if target='all' or target='circle' matching their circle)
- On waiting dashboard (if target='all')
- As AchievementBanner-style slides for urgent announcements

## 4. Tasks

Accessible from More tab for all in-charge roles.
Scope: 'personal' (just for me), 'circle', 'pocket', 'org'

Tasks screen:
- Filter: My Tasks / Assigned to Others / Completed
- Each task card: title, due date (red if overdue), assigned to
- FAB: + Create Task
- Task form: title, description, due date, assign to (member picker), scope

## 5. Nazim Nudges

Nazim can send nudge messages to in-charges.
Targets: all in-charges, only circle ICs, only Bazm IC, specific circle/pocket
Stored in nazim_nudges table.
Displayed as a banner on in-charge dashboards (similar to announcement banner).

## 6. Realtime (Wall Posts + Announcements)

Use Supabase Realtime for:
- Wall posts (new posts appear without refresh)
- Announcements (new announcements appear without refresh)

```dart
// Subscribe to wall posts for current circle
supabase
  .from('wall_posts')
  .stream(primaryKey: ['id'])
  .eq('circle_id', profile.circleId)
  .order('created_at')
  .listen((data) {
    // Update wall posts state
  });
```

## Acceptance Criteria
- [ ] Search returns scoped results (Finance can't search members, etc.)
- [ ] Audit log visible to Nazim only
- [ ] Announcements appear on correct dashboards based on target
- [ ] Realtime wall updates without manual refresh
- [ ] Tasks show overdue indicator in red
