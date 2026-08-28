# BUILD_10 — Member Dashboard + Gamification

Prerequisites: BUILD_00-05, BUILD_04 (widgets).
Reference: 05_SCREENS_ROOFKA.md (Member section), 10_FEATURES_EXTENDED.md.

## Philosophy
Member dashboard = personal Islamic companion first, org tool second.
Daily Hadith, prayer times, streak, achievements are primary.
Org data (which circle, upcoming programs) is secondary.
Necki points are ALWAYS private — never shown to anyone else.

## Bottom Nav (4 tabs)
1. Home — personal dashboard
2. Badges — achievements + milestones
3. Wall — circle wall (read-only for regular members)
4. More — Prayer times, Qibla, Islamic date, Profile, Logout

## member_dashboard.dart
- HeroCard: "Assalamu Alaikum, [Name]"
  Stat 1: Current streak (fire emoji)
  Stat 2: Total programs attended
- Daily Hadith card (full width)
- Prayer times widget (compact — next prayer countdown)
- "MY STREAK" section: streak flame visualization, longest streak
- "MY ACHIEVEMENTS" — horizontal scroll of earned badges
  Each badge: icon + name
  Tap → achievement detail
- "CIRCLE ANNOUNCEMENTS" — active announcements for their circle
- "UPCOMING" — next program (if in-charge has logged future programs)

## member_profile_screen.dart
- Avatar (initials-based, colorNavy background)
- Full name
- Phone
- Joined date
- Circle name
- Streak + longest streak
- Total programs attended
- Ceremonial title (if assigned)
- [Edit Profile] → name + phone only (cannot change circle)

## Streak System
- Streak increments each time member is marked as attended in attendance_records
- Streak breaks if member misses a program (not marked attended)
- 14-day grace period: if no program logged in 14 days, streak does not break — it pauses
- Streak data lives in member_engagement table
- recalculate_engagement() Supabase function triggers after every attendance insert

## Gamification — Achievement Types
Achievements auto-earned (no Nazim approval needed):
- First Program — attend first program
- 3-Streak — attend 3 programs in a row
- 10-Streak — attend 10 in a row
- 25-Streak — 25 in a row (MAJOR — full-screen overlay)
- 50-Streak (MAJOR)
- Perfect Month — attend all programs in a calendar month

Achievement display:
- Common: AchievementBanner (slides in top, 3s, slides out)
- Major: AchievementOverlay (full screen, radiating geometric pattern, 2.5s)
- Queue system: one at a time via AchievementQueueNotifier

## Leaderboard (part of More tab or Badges screen)
- Shows: Rank (1st, 2nd, 3rd...) + Name + Streak count
- Does NOT show Necki points — private always
- Scoped to their circle's members

## member_wall_screen.dart
- Circle wall — read-only for regular members
- Cannot post (only Circle IC and Nazim can post)
- Shows posts from their circle

## Acceptance Criteria
- [ ] Necki points never appear in any UI element
- [ ] Leaderboard shows rank + streak ONLY
- [ ] Achievement queue processes one at a time
- [ ] Major achievements show full-screen overlay
- [ ] Minor achievements show banner (top slide-in)
- [ ] Streak pause (not break) if no program in 14 days
- [ ] member_dashboard has no access to programs list, members list, or expenses
