# Product

Muqaddim — the operating app for a Pakistani student organisation, Islami
Jamiat Talaba.

Written 2026-09-07 from facts established and verified against the live
database and codebase during this project's build, not from an interview.
Anything not directly confirmed is labelled ASSUMPTION.

## Platform

Adaptive native — Flutter, shipping Android and iOS. **Android is the primary
target and the design constraint**: the real device is a cheap Android phone on
an unreliable connection.

## Stack

Flutter · Riverpod (code-generated) · GoRouter (`StatefulShellRoute`) ·
Supabase (Postgres 17.6, RLS-enforced) · Firebase Cloud Messaging for push
only. Server logic lives in SQL functions and RLS policies, not in the client.

## Users

Seven roles, each with its own dashboard and bottom nav:

| role | what they do |
|---|---|
| **Nazim** | Runs a halqa — the whole organisation as a member experiences it |
| **Nazim-e-Ilaqa** | Oversees several halqas; appoints Nazims. Oversight only |
| **Circle In-Charge** | Runs one circle: members, programmes, attendance, the wall |
| **Bazm In-Charge** | Runs the pockets tier |
| **Pocket In-Charge** | Runs one pocket |
| **Finance Rufqa** | Collections, expenses, budgets, the monthly close |
| **Library Rufqa** | Catalogue, loans, requests |
| **Member** | Attends, prays, reads, and is ranked |
| **Guest** | Signed up, wants no circle. Reads the library. On no roster |

## Product Purpose

Replace a paper-and-WhatsApp administration — attendance registers, monthly
Rudad reports, expense ledgers, a lending library — with one app, without
asking anybody to change how the organisation actually works.

## Operating Context

- **Offline is normal, not an edge case.** Writes queue in Hive and sync later;
  every utility (prayer times, Qibla, Hijri date, the daily Hadith) works with
  no signal.
- **Multi-tenant.** A *halqa* is the tenant; an *ilaqa* contains several. 44
  tables carry a restrictive `halqa_seal` policy and one function,
  `can_see_halqa()`, decides all cross-tenant visibility.
- **Authority is enforced in Postgres, never in Dart.** The router's guard is
  defence in depth — it stops a screen rendering, it does not stop a read.

## Capabilities and Constraints

- Attendance is **derived** from marked members plus a guest count, forced by a
  trigger. Never written directly.
- The leaderboard runs in **half-month periods** — 1st–15th, then the 16th to
  month end. Circle and pocket boards are sealed snapshots; the member board is
  live.
- **No board may ever produce a tie.** Every ranking ends on a primary key.
- Prayers are logged for **today and yesterday only**, and count toward
  ranking. Modes: alone, in congregation, qaza (which scores nothing).
- The **Year in Review** is fed by `my_year_in_review()`, which takes no
  profile argument and reads `auth.uid()`.

## Terminology

Halqa (the tenant) · Ilaqa (the region) · Nazim · Rufqa (a promoted member;
plural Rufaqa) · Circle · Pocket · Bazm · Rudad (a periodic written report) ·
Aanat (contributions) · Necki points (private, even from the person who earned
them) · Namaz · Jamiat — **spelled Jamiat, never Jamiyat**.

## Brand Commitments

- The shield mark (`assets/images/logov3.png` — the owner's own artwork, on
  transparency) is the app's icon and the Nazim's office insignia. It marks
  the man in the seat, never the rank. It is PLACED and never redrawn: the
  instruction was that it must not be disturbed "even a dot".
- Existing palette in `lib/app/theme.dart`: deep imperial navy `#03045E`,
  ocean blue `#0077B6`, electric cyan `#00B4D8`, sky `#90E0EF`, ice `#CAF0F8`.
  Light and dark are both shipped and both maintained.
- Urdu/Arabic terms are used as-is. The app does not translate them into
  English approximations.

## Product Principles

- **Nothing counts what was missed.** The prayer card has no "2 of 5" framing
  and no red; an unticked prayer is untinted. A screen that told somebody they
  had failed would be technically right and never opened again.
- **A rule that decides a ranking must be inspectable.** This is why prayer
  privacy was deliberately reversed for the In-Charge and the Nazim.
- **Say what is true on the screen, not only in a comment.** Disclosures change
  when the rule changes.
- A feature built at both ends and connected at neither is the project's most
  common defect. Reachability is part of "done".

## Accessibility & Inclusion

Layouts must survive **320dp at 1.6 text scale** — this is an explicit,
already-honoured constraint in shipped widgets. Colour is never the only
carrier of meaning. Confirmation focus lands on the safe action.

## Evidence on Hand

The live database (one halqa, "Paposh"; 5 circles, 3 pockets, 24 accounts),
`HALQA.md` and `LEADERBOARD.md` as signed contracts, 887 widget/unit tests and
35 live integration tests.

## Open

- ASSUMPTION: iOS is shipped but Android leads; no iOS-specific design
  commitment has been stated by the owner beyond the adhan sound limit.
