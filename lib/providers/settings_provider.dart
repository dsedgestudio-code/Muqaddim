import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/islamic_calendar.dart';
import '../core/prayer_location.dart';
import '../core/realtime.dart';
import '../core/season_window.dart';
import '../core/supabase_service.dart';
import 'auth_provider.dart';

part 'settings_provider.g.dart';

/// Organisation-level settings, stored in `org_settings` rather than hardcoded.
///
/// ⚠️ REPLACES EVERY HARDCODED VALUE. The area name was `'Muqaddim'` in
/// `month_close_provider.dart`, stamped directly into official PDFs and CSVs.
/// If the org deployed a second branch or changed its name, a mobile app update
/// would have been required. Now it reads from the database, and the Nazim can
/// change it from a settings screen without involving a developer.
///
/// Settings are fetched once and cached for the app session. They change so
/// rarely (the org name is not exactly volatile) that a keepAlive provider is
/// the right trade — no stale-while-revalidate complexity for data that moves
/// once a year at most.

@Riverpod(keepAlive: true)
Future<Map<String, String>> orgSettings(Ref ref) async {
  // ⚠️ WATCHED SINCE PATCH 193. This table used to hold only the org name and
  // the coordinates — things that change once a year — so fetch-once-and-cache
  // was the right trade. It now also carries the Nazim's declaration that
  // Ramadan has begun, and the whole point of that is that the halqa turns
  // over TOGETHER, the moment he taps it. Cached for the session, it would
  // reach nobody until they next restarted the app.
  refreshOnChange(ref, table: 'org_settings');

  // ⚠️ SHARED ROWS FIRST, SINCE PATCH 206. The seal returns this halqa's
  // settings AND the organisation-wide ones, which carry `halqa_id IS NULL`.
  // Ordering nulls first means a halqa row overwrites a shared row of the same
  // key as the map is built. The two key sets are disjoint today — location
  // here, season declarations there — so this decides nothing yet; it decides
  // it correctly the first time they overlap.
  final data = await supabase
      .from('org_settings')
      .select('key, value, halqa_id')
      .order('halqa_id', nullsFirst: true);
  final rows = (data as List).cast<Map<String, dynamic>>();
  final settings = {
    // A NULL value used to throw inside a keepAlive provider, so one bad
    // settings row broke orgName for the whole app session.
    for (final row in rows)
      if (row['key'] is String && row['value'] is String)
        row['key'] as String: row['value'] as String,
  };

  // ⚠️ PUSHED INTO A STATIC HOLDER, AND THAT IS NOT LAZINESS. `AdhanAlarm`
  // schedules notifications with no `WidgetRef` and no container to read —
  // it is not a widget. Rather than plumb a container into it, the one place
  // that already loads these values writes them where both the screens and
  // the scheduler can see them. Done here rather than in a listener so it
  // cannot be missed on a refetch: every load applies, including the one
  // after the Nazim saves a new location.
  OrgLocation.applyFrom(settings);

  return settings;
}

/// Writing them back. Nazim only — `org_settings_write` checks `is_nazim()`,
/// and since patch 141 `authenticated` holds no DELETE or TRUNCATE grant on
/// this table at all.
@riverpod
class OrgSettingsActions extends _$OrgSettingsActions {
  @override
  void build() {}

  /// Upsert whichever keys were given, leaving the rest alone.
  ///
  /// ⚠️ UPSERT, NOT UPDATE. A key that was never seeded has no row to update
  /// and an UPDATE would report success having changed nothing — the exact
  /// shape of failure this project keeps finding.
  ///
  /// ⚠️ `onConflict` IS (halqa_id, key) SINCE PATCH 206, NOT THE PRIMARY KEY.
  /// The primary key used to BE `key`, which is why naming it worked; two
  /// halqas both need a `latitude` row, so the key moved to a surrogate id and
  /// identity became the pair. Left as `onConflict: 'key'` this would have
  /// inserted a second row on every save instead of overwriting — silently,
  /// because an insert succeeds.
  ///
  /// Only this halqa's settings are written here. The season declarations are
  /// shared rows (`halqa_id IS NULL`) and are written by `declare_season()`,
  /// which is the only thing allowed to touch them.
  Future<void> save(Map<String, String> values) async {
    if (values.isEmpty) return;
    final halqaId = ref.read(currentProfileProvider).valueOrNull?.effectiveHalqaId;
    if (halqaId == null) return;
    await supabase.from('org_settings').upsert(
      [
        for (final e in values.entries)
          {
            'halqa_id': halqaId,
            'key': e.key,
            'value': e.value,
            'updated_by': currentUserId,
          },
      ],
      onConflict: 'halqa_id,key',
    );
    // Refetching is what re-applies the location — see `orgSettings` above.
    ref.invalidate(orgSettingsProvider);
  }
}

/// The organisation's display name — what appears on reports, PDFs, and the
/// app bar greeting. Falls back to `'Muqaddim'` if the setting has not been
/// seeded (defensive, never expected in production).
@riverpod
String orgName(Ref ref) {
  final settings = ref.watch(orgSettingsProvider).valueOrNull;
  return settings?['area_name'] ?? 'Muqaddim';
}

// ═══════════════════════════════════════════════════════════════════════════
// DEVICE SETTINGS
// ═══════════════════════════════════════════════════════════════════════════

/// The `SharedPreferences` instance `main()` already awaits before `runApp`.
///
/// Held here so a synchronous `build()` can read a preference without turning
/// the whole theme into an `AsyncValue` and flashing the wrong palette on the
/// first frame. Nullable rather than `late` so a widget test that never runs
/// `main()` gets the default instead of a crash.
SharedPreferences? appPrefs;

/// Light or dark, and the switch that changes it.
///
/// ⚠️ ADDED — `main()` read `dark_mode` into an `App` constructor field and
/// nothing ever wrote it back, so `buildDarkTheme()` was unreachable at runtime
/// and BUILD_00's "dark mode toggle works" could not be true. The preference is
/// now owned here: `App` watches it, and every More screen can set it.
@Riverpod(keepAlive: true)
class ThemeModeSetting extends _$ThemeModeSetting {
  static const _key = 'dark_mode';

  @override
  ThemeMode build() =>
      (appPrefs?.getBool(_key) ?? false) ? ThemeMode.dark : ThemeMode.light;

  /// Flip the theme and remember it. The write is fire-and-forget on purpose —
  /// the UI has already changed, and a failed preference write should not undo
  /// a change the user can see.
  Future<void> setDark(bool dark) async {
    state = dark ? ThemeMode.dark : ThemeMode.light;
    await appPrefs?.setBool(_key, dark);
  }
}

/// Which clothes the app wears, as a preference rather than a fact.
///
/// ⚠️ THIS REPLACED A BOOLEAN, AND THE BOOLEAN IS WHY IT HAD TO. The old
/// setting could only answer "seasonal palette: yes or no", and it was only
/// offered WHILE a season was running — most of the year it was a switch that
/// changed nothing, so it was hidden. That left no way to say the one thing
/// people actually asked for: *show me the burgundy*, in September.
///
/// Three seasons now exist and each is a genuinely different world, so this is
/// a choice, not a toggle. [automatic] and [none] between them mean exactly
/// what the boolean meant, which is what makes the migration below lossless.
enum ThemeSeasonChoice {
  /// Follow the calendar and the Nazim's declaration. The default.
  automatic('Automatic', 'Follows the month.', null),

  /// Never change. The person who finds cream hard to read lives here.
  none('Ordinary', 'The usual navy and ocean.', IslamicSeason.none),

  ramadan('Ramadan', 'Teal and gold.', IslamicSeason.ramadan),
  eidUlFitr('Eid ul-Fitr', 'Sage green.', IslamicSeason.eidUlFitr),
  eidUlAdha('Eid ul-Adha', 'Deep burgundy.', IslamicSeason.eidUlAdha);

  const ThemeSeasonChoice(this.label, this.blurb, this.pinned);

  final String label;
  final String blurb;

  /// The season this choice pins the THEME to, or null to follow the calendar.
  final IslamicSeason? pinned;
}

/// The chosen appearance. Device-wide, like `dark_mode` beside it, because it
/// is an appearance preference rather than a fact about the person.
@Riverpod(keepAlive: true)
class ThemeSeasonSetting extends _$ThemeSeasonSetting {
  static const _key = 'theme_season';

  /// ⚠️ THE OLD BOOLEAN'S KEY, READ ONCE AND NEVER WRITTEN. Somebody who
  /// turned the seasonal palette off months ago must not have it switched back
  /// on by an upgrade — that is precisely the complaint the switch existed to
  /// answer. Absent new key plus `seasonal_theme == false` means they said no,
  /// and [ThemeSeasonChoice.none] is how that sentence is spelled now.
  static const _legacyKey = 'seasonal_theme';

  @override
  ThemeSeasonChoice build() {
    final stored = appPrefs?.getString(_key);
    if (stored != null) {
      for (final c in ThemeSeasonChoice.values) {
        if (c.name == stored) return c;
      }
    }
    final legacy = appPrefs?.getBool(_legacyKey);
    if (legacy == false) return ThemeSeasonChoice.none;
    return ThemeSeasonChoice.automatic;
  }

  Future<void> choose(ThemeSeasonChoice choice) async {
    state = choice;
    await appPrefs?.setString(_key, choice.name);
  }
}

/// What the Nazim has declared, read out of `org_settings`.
///
/// ⚠️ NEVER AN ERROR AND NEVER A WAIT. If the settings have not arrived — first
/// launch, no signal, a failed request — this returns "nobody declared" and the
/// caller falls back to the Umm al-Qura prediction. Rule 14: the app works in
/// airplane mode, and a phone with no signal in Ramadan still has to know it is
/// Ramadan.
@Riverpod(keepAlive: true)
SeasonDeclarations seasonDeclarations(Ref ref) {
  final settings = ref.watch(orgSettingsProvider).valueOrNull ?? const {};
  DateTime? read(String key) {
    final raw = settings[key];
    if (raw == null || raw.trim().isEmpty) return null;
    // A malformed value is treated as absent rather than thrown: one bad row
    // must not take the season away from everybody.
    return DateTime.tryParse(raw.trim());
  }

  return (
    ramadanStart: read('ramadan_start'),
    eidUlFitr: read('eid_ul_fitr'),
    eidUlAdha: read('eid_ul_adha'),
  );
}

/// What season it is for this organisation right now — the Nazim's word first,
/// the prediction plus a day behind it.
///
/// ⚠️ NOT THE SAME QUESTION AS THE THEME BELOW. This one is the fact; it
/// ignores anybody's appearance preference, because the greeting, the fast tick
/// and the Iftar card are not decoration.
@Riverpod(keepAlive: true)
IslamicSeason currentSeason(Ref ref) =>
    seasonFor(DateTime.now(), ref.watch(seasonDeclarationsProvider));

/// The Ramadan [currentSeason] is inside, as a pair of dates — or null.
///
/// The sehri alarm arms a week ahead and has to stop at the last night rather
/// than ringing on Eid morning, so it needs the window and not just the season.
@Riverpod(keepAlive: true)
(DateTime, DateTime)? ramadanWindow(Ref ref) =>
    ramadanWindowFor(DateTime.now(), ref.watch(seasonDeclarationsProvider));

/// The season the APP should WEAR right now.
///
/// ⚠️ DIFFERS FROM [currentSeason] IN EXACTLY ONE WAY: a person may PIN the
/// palette to a season, or decline it. Everything else passes through, Eid
/// included.
///
/// It used to collapse both Eids to [IslamicSeason.none], on the earlier
/// decision that a month earned a world and three days got only a greeting.
/// The owner reversed that on 2026-09-13 — the whole app wears sage for the
/// festival days, the same way it wears teal for Ramadan.
@Riverpod(keepAlive: true)
IslamicSeason activeSeason(Ref ref) {
  // ⚠️ A PINNED CHOICE MOVES THE PALETTE AND NOTHING ELSE.
  //
  // Somebody who picks burgundy in September gets a burgundy app. They do not
  // get an Eid greeting card, a fast tick, or sehri times — those read
  // [currentSeason], which is the FACT and has no opinion about anybody's
  // taste. That separation already existed for the boolean opt-out; the picker
  // simply uses it in the other direction.
  final pinned = ref.watch(themeSeasonSettingProvider).pinned;
  return pinned ?? ref.watch(currentSeasonProvider);
}

/// The Nazim's declaration, written.
///
/// `declare_season` is SECURITY INVOKER — `org_settings` already admits only
/// `is_nazim()` to write — so this cannot widen anything. Passing null clears
/// the override and returns the halqa to the prediction.
@riverpod
class SeasonDeclaration extends _$SeasonDeclaration {
  @override
  FutureOr<void> build() {}

  Future<void> declare(String key, DateTime? on) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await supabase.rpc('declare_season', params: {
        'p_key': key,
        'p_date': on?.toIso8601String().split('T').first,
      });
      // The realtime event will arrive too, but not necessarily before the
      // screen rebuilds — and the person who just tapped should see it done.
      ref.invalidate(orgSettingsProvider);
    });
  }
}
