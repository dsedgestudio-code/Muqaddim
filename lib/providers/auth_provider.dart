import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/repositories/auth_repository.dart';
import '../models/profile.dart';

part 'auth_provider.g.dart';

/// Supabase auth events — sign in, sign out, token refresh.
/// The router watches this so a session change re-evaluates every guard.
@riverpod
Stream<AuthState> authState(AuthStateRef ref) {
  return ref.watch(authRepositoryProvider).onAuthStateChange;
}

/// The signed-in user's profile — the most important provider in the app.
///
/// Every role decision in the UI reads from here. Those decisions are hints
/// only: RLS in PostgreSQL is what actually enforces access, so a tampered
/// client can change what it *shows* but never what it can *reach*.
///
/// Returns null when signed out, or when the auth account has no profile row
/// (possible if the profile was removed but the account was not).
@riverpod
class CurrentProfile extends _$CurrentProfile {
  @override
  Future<Profile?> build() async {
    // Re-fetch whenever auth changes, so signing out clears the cached role.
    ref.watch(authStateProvider);

    final repo = ref.watch(authRepositoryProvider);
    return repo.fetchCurrentProfile();
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  /// Update the fields a user may actually change.
  ///
  /// `Profile.toJson()` emits only full_name and phone. The database agrees
  /// independently: UPDATE on `profiles` is granted on those two columns only,
  /// with a trigger backstop. A forged payload is rejected server-side.
  Future<void> updateOwnDetails({String? fullName, String? phone}) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.updateOwnDetails(fullName: fullName, phone: phone);
    ref.invalidateSelf();
  }
}

/// The profile, or throw. Only use inside routes that are already guarded as
/// authenticated — it exists so screens stop writing `!` everywhere.
@riverpod
Profile requireProfile(RequireProfileRef ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null) {
    throw StateError(
      'requireProfile read outside an authenticated route — '
      'no profile is loaded for the current session.',
    );
  }
  return profile;
}

/// True when someone is signed in AND has a profile row.
@riverpod
bool isAuthenticated(IsAuthenticatedRef ref) {
  return ref.watch(currentProfileProvider).valueOrNull != null;
}

/// Signed in, but no profile row exists yet — the waiting/approval state.
@riverpod
bool isAwaitingProfile(IsAwaitingProfileRef ref) {
  final async = ref.watch(currentProfileProvider);
  final repo = ref.read(authRepositoryProvider);
  return repo.currentUser != null &&
      !async.isLoading &&
      async.valueOrNull == null;
}
