import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/islamic_calendar.dart';
import '../core/prayer_location.dart';
import '../core/realtime.dart';
import '../core/season_window.dart';
import '../core/supabase_service.dart';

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

  final data = await supabase.from('org_settings').select('key, value');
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
  /// shape of failure this project keeps finding. `onConflict` names the
  /// primary key so a second save overwrites rather than colliding.
  Future<void> save(Map<String, String> values) async {
    if (values.isEmpty) return;
    await supabase.from('org_settings').upsert(
      [
        for (final e in values.entries)
          {'key': e.key, 'value': e.value, 'updated_by': currentUserId},
      ],
      onConflict: 'key',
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

/// Whether this person wants the app to change clothes in Ramadan.
///
/// ⚠️ ON BY DEFAULT, AND THE SWITCH EXISTS ANYWAY. The owner's call: everyone
/// gets the season without doing anything, and the person who finds cream hard
/// to read — or simply does not want it — has one place to turn it off. A
/// seasonal skin lasts a month; a complaint you cannot answer for a month is
/// worse than a switch nobody uses.
///
/// Device-wide, like `dark_mode` beside it, because it is an appearance
/// preference rather than a fact about the person.
@Riverpod(keepAlive: true)
class SeasonalThemeSetting extends _$SeasonalThemeSetting {
  static const _key = 'seasonal_theme';

  @override
  bool build() => appPrefs?.getBool(_key) ?? true;

  Future<void> setOn(bool on) async {
    state = on;
    await appPrefs?.setBool(_key, on);
  }
}

/// The season the APP should wear right now.
///
/// ⚠️ NOT THE SAME QUESTION AS `seasonToday()`, AND THE DIFFERENCE MATTERS.
/// `seasonToday()` answers "what is today, religiously" and is used for the
/// greeting, the Islamic date card and the observance marks — it must stay
/// true regardless of anybody's appearance preference. This answers "what
/// should the theme look like", which a person is allowed to decline.
///
/// It also collapses Eid to [IslamicSeason.none]: Ramadan is a month and earns
/// a palette, Eid is three days and gets a greeting. See `SeasonPalette`.
///
/// ⚠️ PHASE 2 REPLACES THE SOURCE, NOT THE SHAPE. Ramadan will begin when the
/// Nazim declares it — moon sighting is a person, not a table — falling back
/// to the predicted date plus one day, which is what Pakistan usually keeps.
/// That arrives as a different input to this provider; every widget downstream
/// is already asking the right question.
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
/// ⚠️ DIFFERS FROM [currentSeason] IN EXACTLY ONE WAY: a person may decline the
/// seasonal palette. Everything else passes through, Eid included.
///
/// It used to collapse both Eids to [IslamicSeason.none], on the earlier
/// decision that a month earned a world and three days got only a greeting.
/// The owner reversed that on 2026-09-13 — the whole app wears sage for the
/// festival days, the same way it wears teal for Ramadan.
@Riverpod(keepAlive: true)
IslamicSeason activeSeason(Ref ref) {
  if (!ref.watch(seasonalThemeSettingProvider)) return IslamicSeason.none;
  return ref.watch(currentSeasonProvider);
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
