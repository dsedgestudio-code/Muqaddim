// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'splash_screen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$splashCompleteHash() => r'e1bb53ab7ca2c048a6aaa02caf0b9050cb8f518f';

/// False until the splash has played once — SUGGESTIONS S1.1.
///
/// ⚠️ `keepAlive`, AND THAT IS THE WHOLE POINT. An auto-disposed provider would
/// reset the moment nothing watched it, and the splash would replay on the way
/// back from any screen that dropped the last listener. It plays once per
/// process, which is what "on launch" means.
///
/// The router watches this and holds every route at `/splash` while it is
/// false. Deliberately NOT a `Navigator.push` from inside the splash: routing
/// decisions live in `router.dart`, and a screen that navigates itself is the
/// one that fights the guard on a cold start from a notification.
///
/// Copied from [SplashComplete].
@ProviderFor(SplashComplete)
final splashCompleteProvider = NotifierProvider<SplashComplete, bool>.internal(
  SplashComplete.new,
  name: r'splashCompleteProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$splashCompleteHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$SplashComplete = Notifier<bool>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
