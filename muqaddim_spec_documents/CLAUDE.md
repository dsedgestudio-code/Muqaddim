# CLAUDE.md — Muqaddim App Master Guide

App: **Muqaddim** — Organisation management app for Islami Jamiyat Talaba (non-funded student org)
Stack: Flutter + Supabase + Riverpod + GoRouter
Status: Greenfield — nothing built yet

---

## HOW TO USE THIS FILE

This file is your entry point. It tells you two things:
1. The non-negotiable rules that apply to every single task
2. Which BUILD file to read for the task you're doing

**Never start writing code without reading the relevant BUILD file first.**
**Never violate a rule below, regardless of what seems convenient.**

---

## BUILD SEQUENCE — DO THIS IN ORDER

Each BUILD file is self-contained. Complete one fully before starting the next.

| Step | File | What Gets Built |
|------|------|----------------|
| 0 | `BUILD_00_FOUNDATION.md` | pubspec.yaml, folder scaffold, theme.dart, main.dart |
| 1 | `BUILD_01_SCHEMA.md` | Full Supabase schema, RLS, functions, triggers |
| 2 | `BUILD_02_MODELS.md` | All Dart models |
| 3 | `BUILD_03_PROVIDERS.md` | All Riverpod providers |
| 4 | `BUILD_04_SHARED_WIDGETS.md` | All shared widgets (no screens) |
| 5 | `BUILD_05_AUTH.md` | Login screen + 6-screen onboarding |
| 6 | `BUILD_06_NAZIM.md` | Nazim dashboard + all Nazim screens |
| 7 | `BUILD_07_CIRCLE.md` | Circle In-Charge dashboard + screens |
| 8 | `BUILD_08_BAZM.md` | Bazm In-Charge dashboard + screens |
| 9 | `BUILD_09_POCKET.md` | Pocket In-Charge dashboard + screens |
| 10 | `BUILD_10_MEMBER.md` | Member dashboard + gamification |
| 11 | `BUILD_11_FINANCE.md` | Finance dashboard + screens |
| 12 | `BUILD_12_LIBRARY.md` | Library dashboard + screens |
| 13 | `BUILD_13_RUDAD.md` | Rudad canvas + submission + yearly |
| 14 | `BUILD_14_UTILITIES.md` | Prayer times, Qibla, Islamic date |
| 15 | `BUILD_15_OFFLINE.md` | Hive cache, offline queue, sync |
| 16 | `BUILD_16_EXTENDED.md` | Achievements, search, audit log, heatmap |

---

## NON-NEGOTIABLE RULES — APPLY TO EVERY TASK

### Design Rules
1. **Never hardcode colours.** Use only named constants from `theme.dart`. See BUILD_00 for the definitive list.
2. **Never hardcode text styles.** Always use `AppTextStyles.*`.
3. **20px horizontal padding on every screen.** No exceptions.
4. **Every list screen has a CSV export button** in the app bar.
5. **Every form submission** shows the Lottie success animation (`assets/lottie/success_check.json`).
6. **Every empty state** uses an SVG illustration from `assets/illustrations/` — never just an icon.
7. **Islamic geometric patterns** must appear on: hero cards (8% opacity), empty states (40-50%), utility screens (20-25%), onboarding (25-35%), achievement overlays (animated). They are hidden (0%) on data-heavy list screens.
8. **One animation at a time.** No simultaneous animations. Use the achievement queue system.

### Architecture Rules
9. **RLS is always on.** Never disable RLS to fix a bug. Fix the policy.
10. **Use `assign_role()` Supabase function** for all role changes. Never update profile flags directly.
11. **Role assignment is atomic** — old holder loses role in same DB transaction as new holder gains it.
12. **Hive boxes open before `runApp()`** — never lazy-open boxes.
13. **Optimistic UI for queueable actions** — log program, mark attendance, log expense: save to Hive immediately, show success, sync to Supabase silently.
14. **Offline features need zero network**: prayer times, Qibla, Islamic date, hadiths, prayer alarms — all local.
15. **Session cached always** — never force re-login unless session genuinely expired (12 days).

### Access Control Rules (memorise these)
16. **Nazim never sees join requests — with ONE door, opened 2026-09-12.** He still cannot read `circle_join_requests`: RLS refuses him the table (`cjr_select_circle_ic` and `cjr_select_own` are its only SELECT policies) and no screen lists it. The single exception is the **Waiting screen** (`/nazim/waiting`, patch 188): `waiting_members()` hands him one request id per waiting person **in his own halqa**, so he can **ACCEPT** somebody into the circle they asked for. **He may never decline** — turning somebody away stays the In-Charge's. This exists to break a real deadlock: on a new halqa nobody can be placed without an In-Charge, and no In-Charge can be appointed without somebody placed. Do not surface this list anywhere else, and do not add a decline button to it.
17. **Circle In-Charge has ZERO authority over pockets.** Read-only view of pocket names/member count. Cannot add, edit, delete pocket members, programs, or expenses.
18. **Bazm In-Charge manages ALL pockets.** No pocket self-join — Bazm IC or Pocket IC adds members manually.
19. **Finance only sees pocket expenses where `submitted_to_finance = TRUE`.** Never raw pocket expenses.
20. **Pocket members may not have app accounts** (`profile_id` nullable on `org_members`). Handle NULL gracefully everywhere.
21. **Necki points are always private.** Never display publicly. Leaderboard shows rank and streak only.
22. **Ranks require Nazim approval.** Never auto-assign Jamiyat ranks.
23. **Yearly Rudad button does not render** until all 12 monthly Rudad are submitted.
24. **Rudad templates are fixed.** Never modify template structure. They are exact replicas of paper forms.

### Data Rules
25. `members` table = pocket members (may not have app accounts, `profile_id` nullable)
26. `profiles` table = everyone with an app account (circle members, all in-charges, Nazim)
27. **Streaks and engagement** live in `member_engagement` table — covers both types via `entity_type` ('profile' or 'member') and `entity_id`.
28. Reports and Rudad are the same system. The `rudad_reports` table IS the reports system. There is no separate generic reports table.
29. `pockets.circle_id` = geographic grouping ONLY. Does not grant Circle IC any authority.

---

## ROLE SYSTEM — QUICK REFERENCE

| Flag / Value | Who | What They Control |
|---|---|---|
| `role = 'nazim'` | Nazim | Everything. Full admin. |
| `role = 'roofka'` | All non-Nazim with app access | Base level |
| `is_circle_incharge = true` | Circle IC | Their circle's members, programs, expenses, Rudad, wall |
| `is_bazm_incharge = true` | Bazm IC | ALL pockets — members, programs, expenses, Rudad review |
| `is_pocket_incharge = true` | Pocket IC | Their pocket only — members, programs, expenses, Rudad |
| `department = 'finance'` | Finance Roofka | Donations, all submitted expenses, financial reports |
| `department = 'library'` | Library Roofka | Books, loans |
| (no flags) | Regular member | Personal dashboard, gamification, utilities, own wall |

Roofka is a system rank. In-charge roles and departments are responsibilities layered on top.
Nazim assigns all system roles. Circle IC and Bazm IC can assign ceremonial titles to their own members.

---

## IF ANYTHING IS AMBIGUOUS

The BUILD file for that section is the source of truth. The BUILD file overrides this CLAUDE.md if there is any conflict in detail (CLAUDE.md sets principles; BUILD files set specifics). Do not invent solutions not described in the BUILD file. Do not use packages not listed in BUILD_00_FOUNDATION.md.
