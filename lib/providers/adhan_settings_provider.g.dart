// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'adhan_settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$adhanSettingsHash() => r'c68c52e21ed02efe5cae6bd5b45b48a3e95d5a08';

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
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
