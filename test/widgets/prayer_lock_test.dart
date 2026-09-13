import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/prayer_location.dart';
import 'package:muqaddim/core/prayer_schedule.dart';
import 'package:muqaddim/providers/prayer_log_provider.dart';
import 'package:muqaddim/widgets/prayer_check_card.dart';

/// A prayer cannot be ticked before its time has come.
///
/// ── WHY ───────────────────────────────────────────────────────────────────
///
/// Reported from production, by a Circle In-Charge, about himself: "I can lie
/// and mark all the prayers … instead of that I think it's better if the
/// option was locked the moment the app detected that it's time for the
/// prayer." The owner chose the shape: locked until the prayer's time, then
/// open for the rest of the day.
///
/// ── ⚠️ WHY EVERY TEST PINS AN INSTANT ─────────────────────────────────────
///
/// Each chip's state is now a function of the clock, so a test that let
/// `DateTime.now()` through would assert a different thing every hour — green
/// all morning and red after Isha, for no change in the code. `PrayerCheckCard`
/// takes a `now` for exactly this, the way `DashboardHeader` already did.
///
/// The instants come from `prayer_schedule` itself rather than from constants
/// typed in here: hard-coding "Asr is at 16:55" would pass today and rot the
/// first time the organisation's coordinates move, and it would also let a
/// timezone mistake in the production code agree with the same mistake copied
/// into the test.
void main() {
  final slots = slotsOf(prayerTimesFor(
    OrgLocation.latitude,
    OrgLocation.longitude,
    date: DateTime(2026, 9, 13),
  ));
  DateTime timeOf(Prayer p) =>
      slots.firstWhere((s) => s.name == p.label).time;

  Future<void> pump(
    WidgetTester tester, {
    required DateTime now,
    Set<String> logged = const {},
  }) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        // Synchronous, not `async` — a future here leaves the card in its
        // loading state, where every chip is disabled and the lock cannot be
        // told apart from "still fetching".
        todaysPrayersProvider.overrideWith(() => _FakeToday(logged)),
        prayerStreakProvider.overrideWith((ref) => 3),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SingleChildScrollView(child: PrayerCheckCard(now: now)),
        ),
      ),
    ));
    await tester.pump();
  }

  /// The chip carries a clock glyph only while it is locked.
  bool isLocked(WidgetTester tester, Prayer p) {
    final chip = find.ancestor(
      of: find.text(p.label),
      matching: find.byType(ChoiceChip),
    );
    return tester
        .widgetList<Icon>(find.descendant(
          of: chip,
          matching: find.byIcon(Icons.schedule_rounded),
        ))
        .isNotEmpty;
  }

  testWidgets('before Fajr, all five are locked', (tester) async {
    // An hour before the earliest prayer of the day.
    await pump(tester, now: timeOf(Prayer.fajr).subtract(const Duration(hours: 1)));

    for (final p in Prayer.values) {
      expect(isLocked(tester, p), isTrue, reason: '${p.label} should be locked');
    }
  });

  testWidgets('a prayer opens at its own time and stays open all day',
      (tester) async {
    // One minute past Asr: Fajr, Dhuhr and Asr are open; Maghrib and Isha are
    // not. This is the case the whole feature turns on — "open for the rest of
    // the day" means Fajr must NOT re-lock once Dhuhr has come.
    await pump(tester, now: timeOf(Prayer.asr).add(const Duration(minutes: 1)));

    expect(isLocked(tester, Prayer.fajr), isFalse);
    expect(isLocked(tester, Prayer.dhuhr), isFalse);
    expect(isLocked(tester, Prayer.asr), isFalse);
    expect(isLocked(tester, Prayer.maghrib), isTrue);
    expect(isLocked(tester, Prayer.isha), isTrue);
  });

  testWidgets('tapping a locked prayer says when it opens, and writes nothing',
      (tester) async {
    await pump(tester, now: timeOf(Prayer.fajr).add(const Duration(minutes: 1)));

    expect(isLocked(tester, Prayer.isha), isTrue);
    await tester.tap(find.text('Isha'));
    await tester.pump();

    // Names the prayer and an actual clock time — not "not yet", which tells
    // somebody they are wrong without telling them anything useful.
    expect(find.textContaining('Isha opens at'), findsOneWidget);

    // ⚠️ AND THE TICK DID NOT HAPPEN. The chip stays locked, which it could
    // not be if `setPrayer` had run — a message on screen over a prayer that
    // was written anyway would be the worst of both.
    expect(isLocked(tester, Prayer.isha), isTrue);
  });

  testWidgets('a prayer already ticked is never locked', (tester) async {
    // The clock is rolled back behind Isha's time while Isha is on record —
    // which happens for real to anyone who crosses a timezone, and must not
    // strand them with a tick they cannot undo.
    await pump(
      tester,
      now: timeOf(Prayer.fajr).add(const Duration(minutes: 1)),
      logged: {Prayer.isha.value},
    );

    expect(isLocked(tester, Prayer.isha), isFalse,
        reason: 'unticking a mistake must stay possible');
  });
}

/// `todaysPrayersProvider` with a fixed answer and no network.
class _FakeToday extends TodaysPrayers {
  final Set<String> _logged;
  _FakeToday(this._logged);

  @override
  Future<Set<String>> build() async => _logged;
}
