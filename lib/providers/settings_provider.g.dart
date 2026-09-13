// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$orgSettingsHash() => r'288656a80c305e9a8743e18c76fb1ff9393899e5';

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
String _$seasonDeclarationsHash() =>
    r'dd7ca6996b67aa301a513639eda741e51558856d';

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
///
/// Copied from [seasonDeclarations].
@ProviderFor(seasonDeclarations)
final seasonDeclarationsProvider = Provider<SeasonDeclarations>.internal(
  seasonDeclarations,
  name: r'seasonDeclarationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$seasonDeclarationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef SeasonDeclarationsRef = ProviderRef<SeasonDeclarations>;
String _$currentSeasonHash() => r'a75da66411e69ba527bb29cff4004d5a58bd40ed';

/// What season it is for this organisation right now — the Nazim's word first,
/// the prediction plus a day behind it.
///
/// ⚠️ NOT THE SAME QUESTION AS THE THEME BELOW. This one is the fact; it
/// ignores anybody's appearance preference, because the greeting, the fast tick
/// and the Iftar card are not decoration.
///
/// Copied from [currentSeason].
@ProviderFor(currentSeason)
final currentSeasonProvider = Provider<IslamicSeason>.internal(
  currentSeason,
  name: r'currentSeasonProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$currentSeasonHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CurrentSeasonRef = ProviderRef<IslamicSeason>;
String _$ramadanWindowHash() => r'155989afdf2542e8df5d82e88f16163f0295b022';

/// The Ramadan [currentSeason] is inside, as a pair of dates — or null.
///
/// The sehri alarm arms a week ahead and has to stop at the last night rather
/// than ringing on Eid morning, so it needs the window and not just the season.
///
/// Copied from [ramadanWindow].
@ProviderFor(ramadanWindow)
final ramadanWindowProvider = Provider<(DateTime, DateTime)?>.internal(
  ramadanWindow,
  name: r'ramadanWindowProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$ramadanWindowHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef RamadanWindowRef = ProviderRef<(DateTime, DateTime)?>;
String _$activeSeasonHash() => r'd0c87af208510bd826e99a7081c06df441adc401';

/// The season the APP should WEAR right now.
///
/// ⚠️ DIFFERS FROM [currentSeason] IN EXACTLY ONE WAY: a person may decline the
/// seasonal palette. Everything else passes through, Eid included.
///
/// It used to collapse both Eids to [IslamicSeason.none], on the earlier
/// decision that a month earned a world and three days got only a greeting.
/// The owner reversed that on 2026-09-13 — the whole app wears sage for the
/// festival days, the same way it wears teal for Ramadan.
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
String _$seasonDeclarationHash() => r'601b1ea09353518bb89412ef99316c4a19040e68';

/// The Nazim's declaration, written.
///
/// `declare_season` is SECURITY INVOKER — `org_settings` already admits only
/// `is_nazim()` to write — so this cannot widen anything. Passing null clears
/// the override and returns the halqa to the prediction.
///
/// Copied from [SeasonDeclaration].
@ProviderFor(SeasonDeclaration)
final seasonDeclarationProvider =
    AutoDisposeAsyncNotifierProvider<SeasonDeclaration, void>.internal(
  SeasonDeclaration.new,
  name: r'seasonDeclarationProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$seasonDeclarationHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$SeasonDeclaration = AutoDisposeAsyncNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
