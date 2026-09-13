// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'adhan_settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$adhanSettingsHash() => r'8c986a7f1ce383e80084a1145c889a544f027c7e';

/// Which prayers this person wants the adhan for, and which sound.
///
/// ⚠️ EVERY KEY IS SCOPED TO THE ACCOUNT, AND THAT IS BUILD_18 ITEM 31.
///
/// The prayer screen stored these as `adhan_Fajr`, `adhan_Dhuhr` … in the
/// device-wide `settings` box with **no user id anywhere in the key**. So on a
/// shared phone — which is every device during testing, and a pocket's one
/// handset in the field — one person's choices were everybody's. Turn on Fajr,
/// hand the phone over, and the next person has Fajr on and never chose it.
/// That is the report "the prayer alarm carries from one person to ALL".
///
/// It is the same shape as the achievement bug and gets the same treatment: the
/// uid goes in the key. Signing out does not clear the box, so anything else
/// would leak between accounts.
///
/// ⚠️ AND THE ALARM IS RE-ARMED ON EVERY CHANGE. The switch is only half the
/// feature; without the reschedule below it writes a preference that nothing
/// acts on, which is exactly the state this screen was in before.
///
/// Copied from [AdhanSettings].
@ProviderFor(AdhanSettings)
final adhanSettingsProvider =
    NotifierProvider<AdhanSettings, AdhanPrefs>.internal(
  AdhanSettings.new,
  name: r'adhanSettingsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$adhanSettingsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$AdhanSettings = Notifier<AdhanPrefs>;
String _$ramadanAlarmSettingsHash() =>
    r'd9cf27881f2851956b76e79aa524a38ee855d6b7';

/// The three Ramadan reminders, and whether this person wants them.
///
/// ⚠️ PER ACCOUNT, LIKE THE ADHAN'S, AND FOR THE SAME REASON. Every device in
/// this organisation is shared; a device-wide key would hand one person's
/// 4am sehri alarm to whoever else uses the phone. See [AdhanSettings].
///
/// ⚠️ AND SEPARATE FROM THE ADHAN, NOT FOLDED INTO IT. Somebody can want a
/// sehri alarm and no adhan, or five adhans and no iftar notification. Sharing
/// the switch would make one of those impossible and the other surprising.
///
/// Copied from [RamadanAlarmSettings].
@ProviderFor(RamadanAlarmSettings)
final ramadanAlarmSettingsProvider =
    NotifierProvider<RamadanAlarmSettings, RamadanAlarmPrefs>.internal(
  RamadanAlarmSettings.new,
  name: r'ramadanAlarmSettingsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$ramadanAlarmSettingsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$RamadanAlarmSettings = Notifier<RamadanAlarmPrefs>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
