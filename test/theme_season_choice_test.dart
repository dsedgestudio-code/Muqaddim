import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/providers/settings_provider.dart';

/// The appearance picker remembers what it was told, including by the boolean
/// it replaced.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST ────────────────────────────────────
///
/// The seasonal palette used to be a `bool seasonal_theme`, and the only
/// reason it existed was for somebody to say NO. Replacing it with a picker
/// throws that answer away unless the new setting reads the old key: the
/// person who turned cream-on-teal off in March would open the upgraded app
/// in Ramadan and find it back on, with nothing in the release notes to
/// explain it. That is silent, it is personal, and it is invisible in code
/// review because both keys read fine on their own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ThemeSeasonChoice> readWith(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    appPrefs = await SharedPreferences.getInstance();
    return ThemeSeasonSetting().build();
  }

  test('a fresh install follows the calendar', () async {
    expect(await readWith({}), ThemeSeasonChoice.automatic);
  });

  test('somebody who turned the old switch OFF stays off', () async {
    expect(
      await readWith({'seasonal_theme': false}),
      ThemeSeasonChoice.none,
      reason: 'the upgrade must not re-enable a palette they declined',
    );
  });

  test('somebody who left the old switch ON follows the calendar', () async {
    // On, then and now, means "show me the season" — which is automatic.
    expect(await readWith({'seasonal_theme': true}), ThemeSeasonChoice.automatic);
  });

  test('a choice made in the picker beats the legacy boolean', () async {
    expect(
      await readWith({'seasonal_theme': false, 'theme_season': 'eidUlAdha'}),
      ThemeSeasonChoice.eidUlAdha,
    );
  });

  test('a key written by a newer build falls back rather than throwing',
      () async {
    // Forward compatibility costs one loop and saves a crash loop on
    // downgrade, which is the one failure a settings read cannot recover from.
    expect(await readWith({'theme_season': 'muharram'}),
        ThemeSeasonChoice.automatic);
  });

  test('every pinnable choice names a season the theme knows', () {
    for (final choice in ThemeSeasonChoice.values) {
      if (choice.pinned == null) continue;
      expect(IslamicSeason.values, contains(choice.pinned));
    }
    // And every season is reachable, so a new one cannot be added to the enum
    // without also being offered to people.
    expect(
      ThemeSeasonChoice.values.map((c) => c.pinned).whereType<IslamicSeason>(),
      containsAll(IslamicSeason.values),
    );
  });
}
