// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$authStateHash() => r'2d2eb6b83ca7360c88ddb3fe6197768d5b57ca55';

/// Supabase auth events — sign in, sign out, token refresh.
/// The router watches this so a session change re-evaluates every guard.
///
/// Copied from [authState].
@ProviderFor(authState)
final authStateProvider = StreamProvider<AuthState>.internal(
  authState,
  name: r'authStateProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$authStateHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AuthStateRef = StreamProviderRef<AuthState>;
String _$requireProfileHash() => r'457f2e67b2d2c4ec3785dcfbeec1d4f2053563c1';

/// The profile, or throw. Only use inside routes that are already guarded as
/// authenticated — it exists so screens stop writing `!` everywhere.
///
/// Copied from [requireProfile].
@ProviderFor(requireProfile)
final requireProfileProvider = AutoDisposeProvider<Profile>.internal(
  requireProfile,
  name: r'requireProfileProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$requireProfileHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef RequireProfileRef = AutoDisposeProviderRef<Profile>;
String _$isAuthenticatedHash() => r'2cedb31eafbd4b1898b09c8b83b7e9c0a23dd561';

/// True when someone is signed in AND has a profile row.
///
/// Copied from [isAuthenticated].
@ProviderFor(isAuthenticated)
final isAuthenticatedProvider = AutoDisposeProvider<bool>.internal(
  isAuthenticated,
  name: r'isAuthenticatedProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$isAuthenticatedHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef IsAuthenticatedRef = AutoDisposeProviderRef<bool>;
String _$isAwaitingProfileHash() => r'8bc82e9bcdf1a65fd4723a90040ad06ddd763953';

/// Signed in, but no profile row exists yet — the waiting/approval state.
///
/// Copied from [isAwaitingProfile].
@ProviderFor(isAwaitingProfile)
final isAwaitingProfileProvider = AutoDisposeProvider<bool>.internal(
  isAwaitingProfile,
  name: r'isAwaitingProfileProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$isAwaitingProfileHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef IsAwaitingProfileRef = AutoDisposeProviderRef<bool>;
String _$currentProfileHash() => r'666b506f62f97f37f523ce4cd2ce94f0b25f061a';

/// The signed-in user's profile — the most important provider in the app.
///
/// Every role decision in the UI reads from here. Those decisions are hints
/// only: RLS in PostgreSQL is what actually enforces access, so a tampered
/// client can change what it *shows* but never what it can *reach*.
///
/// Returns null when signed out, or when the auth account has no profile row
/// (possible if the profile was removed but the account was not).
///
/// ── ⚠️ IT DOES NOT NOTICE A ROLE SOMEBODY ELSE CHANGED ────────────────────
/// This is fetched once and then held. The only things that re-fetch it are
/// an `authStateProvider` emission and the handful of `invalidate` calls the
/// person makes about THEMSELVES — picking a halqa, editing their own name,
/// a guest becoming a member.
///
/// Nothing here reacts to the Nazim appointing you. `profiles` is not in the
/// `supabase_realtime` publication, so there is no push either. The result,
/// observed in production: the Nazim makes somebody a Circle In-Charge, that
/// person opens the app, and it still shows them as a plain member until the
/// next Supabase token refresh fires an auth event — which is the fifteen to
/// twenty minutes the owner reported, not a disposal race.
///
/// [refreshOnResume] in `app.dart` is the fix that needs no schema change:
/// coming back to the app re-asks. The complete fix is to publish `profiles`
/// to realtime so the change arrives in under a second; that is a database
/// patch and is not done here.
///
/// Copied from [CurrentProfile].
@ProviderFor(CurrentProfile)
final currentProfileProvider =
    AutoDisposeAsyncNotifierProvider<CurrentProfile, Profile?>.internal(
  CurrentProfile.new,
  name: r'currentProfileProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$currentProfileHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$CurrentProfile = AutoDisposeAsyncNotifier<Profile?>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
