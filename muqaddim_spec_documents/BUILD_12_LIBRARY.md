# BUILD_12 — Library Dashboard + Screens

Prerequisites: BUILD_00-05 complete.
Reference: 07_SCREENS_LIBRARY.md (full detailed spec already exists — follow it exactly).

## Who Can Access Library
- Library Roofka (department='library')
- Nazim (via /nazim/library overlay)

## Key Rule
Librarian sees NO join requests, NO programs, NO reports, NO circle/pocket structure.
The ONLY place members appear to the librarian is in the "Borrower" search inside the Issue Book bottom sheet.

## Bottom Nav (4 tabs)
1. Home — Library dashboard
2. Books — Full catalogue
3. Loans — All loan activity
4. More — Qibla, Islamic Date, Logout

## Screens to build
All 4 screens are fully specified in BUILD_01 (07_SCREENS_LIBRARY.md).
Build them in this order:
1. library_dashboard.dart
2. books_screen.dart
3. book_detail_screen.dart
4. loans_screen.dart

Plus bottom sheets:
- Issue Book bottom sheet
- Mark Returned bottom sheet
- Add/Edit Book bottom sheet

## Borrower Search (Issue Book sheet)
- Searches across ALL org_members (both circle and pocket members)
- Librarian does NOT see a members screen — search only appears here
- Search by name — show matching results as dropdown
- Handle profile_id=NULL gracefully (pocket members without accounts)
- Store borrower_name as denormalised string in book_loans

## Book Loans — borrower_type field
book_loans.borrower_type = 'profile' or 'org_member'
book_loans.borrower_id = profile.id or org_member.id
book_loans.borrower_name = denormalised name string (always set — for display)

## CSV Exports (both screens have export button)
Books: Title, Author, Total Copies, Available, On Loan
Loans (respects active filter): Book Title, Borrower Name, Issue Date, Due Date, Return Date, Status, Days On Loan

## Acceptance Criteria
- [ ] Library dashboard shows correct availability stats
- [ ] Overdue section only appears if overdue count > 0, uses red
- [ ] Issue Book sheet searches all org_members (not just one type)
- [ ] Mark Returned updates is_returned=TRUE and returned_at correctly
- [ ] Delete book disabled if active loans exist
- [ ] Library Roofka cannot access any non-library routes
