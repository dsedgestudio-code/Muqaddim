@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/providers/prayer_log_provider.dart';
import 'package:muqaddim/providers/settings_provider.dart';
import 'package:muqaddim/widgets/prayer_check_card.dart';
import '../support/preview_fonts.dart';

/// The prayer card during Ramadan: Sehri and Iftar, and today's fast.
///
/// ⚠️ THE CLOCK IS PINNED. Every chip's state depends on the time of day since
/// the lock landed, and the times themselves move a minute or two a day — a
/// golden reading `DateTime.now()` would go red overnight on its own, which
/// teaches people to re-baseline goldens without looking.
void main() {
  setUpAll(loadPreviewFonts);

  Future<void> pump(
    WidgetTester tester, {
    required bool fasted,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = const Size(1170, 1500);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentSeasonProvider.overrideWithValue(IslamicSeason.ramadan),
        todaysPrayersProvider.overrideWith(() => _Prayed({'fajr', 'dhuhr'})),
        todaysFastProvider.overrideWith(() => _Fasted(fasted)),
        prayerStreakProvider.overrideWith((ref) => 6),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        home: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: SingleChildScrollView(
            // Mid-afternoon in Karachi: Fajr, Dhuhr and Asr open, Maghrib and
            // Isha still locked — the state a fasting person spends most of the
            // day in.
            child: PrayerCheckCard(now: DateTime.utc(2027, 2, 15, 10)),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('ramadan card — not yet ticked', (tester) async {
    await pump(tester,
        fasted: false, theme: buildAppTheme(season: IslamicSeason.ramadan));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/ramadan_card_untkicked.png'));
  });

  testWidgets('ramadan card — fasted, at night', (tester) async {
    await pump(tester,
        fasted: true, theme: buildDarkTheme(season: IslamicSeason.ramadan));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/ramadan_card_fasted.png'));
  });
}

class _Prayed extends TodaysPrayers {
  final Set<String> _v;
  _Prayed(this._v);
  @override
  Future<Set<String>> build() async => _v;
}

class _Fasted extends TodaysFast {
  final bool _v;
  _Fasted(this._v);
  @override
  Future<bool> build() async => _v;
}
