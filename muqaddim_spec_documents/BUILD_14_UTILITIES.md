# BUILD_14 — Utilities

Prerequisites: BUILD_00-04 complete.
Reference: 08_SCREENS_SHARED.md, design_ref_02.jpg (prayer times), design_ref_03.jpg (Qibla), design_ref_11.jpg (prayer hero).

## Key Rule
ALL utilities work with airplane mode ON. Zero network calls.
Prayer times: calculated via adhan package.
Islamic date: calculated via hijri package.
Qibla: calculated via flutter_qiblah package.
Hadiths: loaded from assets/content/hadiths.json.

## Access
All roles access utilities via their "More" tab.
utilities_screen.dart is a hub with 3 options: Prayer Times, Qibla, Islamic Date.

## prayer_times_screen.dart
Reference: design_ref_11.jpg (primary), design_ref_02.jpg (list layout).

Layout:
- Hero section: countdown to next prayer (large Poppins Bold number)
  "Next: [Prayer Name] in [HH:MM:SS]"
- Horizontal scrollable prayer chips: Fajr, Dhuhr, Asr, Maghrib, Isha
  Each chip: prayer icon + name + time. Active prayer: colorAccent background.
- Below: full prayer list in card format
- Adhan notification toggle per prayer (stored in Hive settings box)
- Date display: today's Islamic + Gregorian date

Implementation:
```dart
// Use adhan package for prayer time calculation
// Location: use device GPS or stored location preference
// Calculation method: Karachi (appropriate for Pakistan)
final params = CalculationMethod.karachi.getParameters();
final coords = Coordinates(lat, lng);
final prayerTimes = PrayerTimes.today(coords, params);
```

## qibla_screen.dart
Reference: design_ref_03.jpg.

- Full-screen layout
- Circular compass: colorNavy gradient disc, 240px diameter
- Needle: colorAccent (#00B4D8) pointing to Mecca
- Degree labels: white, Inter 12px
- Geometric pattern at 20-25% opacity as background
- "Qibla: [X]° from North" label below compass
- Uses flutter_qiblah package

## islamic_date_screen.dart
- Large Hijri date display (Poppins Bold, colorNavy)
- Gregorian date below
- Islamic month name in Arabic + transliteration
- Seasonal detection (Ramadan, Eid) via hijri package
  Ramadan: show Ramadan-specific UI (crescent moon, special colour)
  Eid days: show Eid greeting (fades in on first open, 2s, fades out)
- Monthly Hijri calendar view

## Seasonal Screens
Fade in on first app open of that day. 2s display. Fade out automatically.
No button needed.
Detected via hijri package — no network call.
Ramadan, Eid ul-Fitr, Eid ul-Adha.

## Acceptance Criteria
- [ ] All utilities work with no internet connection
- [ ] Prayer times calculated correctly for Karachi (verify against known prayer times)
- [ ] Qibla compass rotates correctly with device orientation
- [ ] Islamic date matches known Hijri date
- [ ] Ramadan/Eid detection triggers seasonal UI
