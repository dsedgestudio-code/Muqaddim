// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$orgSettingsHash() => r'6823611adcd81aba600f9d9a91df991bff166b3c';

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
///
/// Copied from [orgSettings].
@ProviderFor(orgSettings)
final orgSettingsProvider = FutureProvider<Map<String, String>>.internal(
  orgSettings,
  name: r'orgSettingsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$orgSettingsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OrgSettingsRef = FutureProviderRef<Map<String, String>>;
String _$orgNameHash() => r'59483193834654bb693ae4d8821d2659e6ed6594';

/// The organisation's display name — what appears on reports, PDFs, and the
/// app bar greeting. Falls back to `'Muqaddim'` if the setting has not been
/// seeded (defensive, never expected in production).
///
/// Copied from [orgName].
@ProviderFor(orgName)
final orgNameProvider = AutoDisposeProvider<String>.internal(
  orgName,
  name: r'orgNameProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$orgNameHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OrgNameRef = AutoDisposeProviderRef<String>;
String _$activeSeasonHash() => r'a6e95da10f7e02d057a65f884a416bb6badcf200';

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
///
/// Copied from [activeSeason].
@ProviderFor(activeSeason)
final activeSeasonProvider = Provider<IslamicSeason>.internal(
  activeSeason,
  name: r'activeSeasonProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$activeSeasonHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ActiveSeasonRef = ProviderRef<IslamicSeason>;
String _$orgSettingsActionsHash() =>
    r'4bace442d08098a5fee299ed341609cb8742044b';

/// Writing them back. Nazim only — `org_settings_write` checks `is_nazim()`,
/// and since patch 141 `authenticated` holds no DELETE or TRUNCATE grant on
/// this table at all.
///
/// Copied from [OrgSettingsActions].
@ProviderFor(OrgSettingsActions)
final orgSettingsActionsProvider =
    AutoDisposeNotifierProvider<OrgSettingsActions, void>.internal(
  OrgSettingsActions.new,
  name: r'orgSettingsActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$orgSettingsActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$OrgSettingsActions = AutoDisposeNotifier<void>;
String _$themeModeSettingHash() => r'16db0537ae03554c52b84bac420b42346591956c';

/// Light or dark, and the switch that changes it.
///
/// ⚠️ ADDED — `main()` read `dark_mode` into an `App` constructor field and
/// nothing ever wrote it back, so `buildDarkTheme()` was unreachable at runtime
/// and BUILD_00's "dark mode toggle works" could not be true. The preference is
/// now owned here: `App` watches it, and every More screen can set it.
///
/// Copied from [ThemeModeSetting].
@ProviderFor(ThemeModeSetting)
final themeModeSettingProvider =
    NotifierProvider<ThemeModeSetting, ThemeMode>.internal(
  ThemeModeSetting.new,
  name: r'themeModeSettingProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$themeModeSettingHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ThemeModeSetting = Notifier<ThemeMode>;
String _$seasonalThemeSettingHash() =>
    r'c282dc8496955eb69040dc6c5323261838508c78';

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
///
/// Copied from [SeasonalThemeSetting].
@ProviderFor(SeasonalThemeSetting)
final seasonalThemeSettingProvider =
    NotifierProvider<SeasonalThemeSetting, bool>.internal(
  SeasonalThemeSetting.new,
  name: r'seasonalThemeSettingProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$seasonalThemeSettingHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$SeasonalThemeSetting = Notifier<bool>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
