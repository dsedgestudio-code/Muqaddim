import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/realtime.dart';
import '../core/repositories/auth_repository.dart';
import '../models/profile.dart';

part 'auth_provider.g.dart';

// ═══════════════════════════════════════════════════════════════════════════
// THE AUTH CHAIN, AND WHAT EACH LINK GUARANTEES
//
//   authStateProvider  (keepAlive, a Stream of Supabase auth events)
//        ↓ watched by
//   currentProfileProvider  (re-fetches whenever that stream emits)
//        ↓ listened to by
//   _ProfileRefresh in router.dart  (a ChangeNotifier, NOT a watch)
//        ↓ notifies
//   GoRouter.refreshListenable → redirect() re-evaluates
//
// ⚠️ NOTHING IN THIS CHAIN AUTO-DISPOSES, AND IT DID NOT BEFORE EITHER.
// `routerProvider` is keepAlive; it builds `_ProfileRefresh`, which holds a
// permanent `ref.listen` on `currentProfileProvider`; and that provider
// `ref.watch`es this one. A listened-to provider is not disposed, so the whole
// chain has been alive for the life of the process since the router existed.
// The explicit `keepAlive` here says so out loud rather than depending on a
// listener three links away that a future refactor could remove.
//
// ⚠️ AND THAT IS WHY DISPOSAL WAS NEVER THE BUG. A torn-down and re-subscribed
// stream costs one frame; the symptom being chased was a Circle In-Charge
// seeing himself as a plain member for FIFTEEN TO TWENTY MINUTES, which is not
// a frame — it is the interval until the next Supabase token refresh. See
// `currentProfileProvider` below for what actually causes that and what fixes
// it.
//
// SIGN-OUT STILL CLEARS EVERYTHING. `keepAlive` keeps the STREAM alive, not any
// profile value: a `signedOut` event is an emission like any other, so
// `currentProfileProvider` rebuilds, `fetchCurrentProfile` sees a null
// `currentUser` and returns null, `_ProfileRefresh` notifies, and `redirect`
// sends a null profile to `/login`. Keeping the stream alive is what makes that
// event reliably observed — an auto-disposed stream is one nobody is listening
// to when it matters.
// ═══════════════════════════════════════════════════════════════════════════

/// Supabase auth events — sign in, sign out, token refresh.
/// The router watches this so a session change re-evaluates every guard.
@Riverpod(keepAlive: true)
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
///
/// ── ⚠️ IT DOES NOT NOTICE A ROLE SOMEBODY ELSE CHANGED ────────────────────
/// This is fetched once and then held. The only things that re-fetch it are
/// an `authStateProvider` emission and the handful of `invalidate` calls the
/// person makes about THEMSELVES — picking a halqa, editing their own name,
/// a guest becoming a member.
///
/// None of that reacts to the Nazim appointing you, and `profiles` carried no
/// realtime subscription either. The result, observed in production: the Nazim
/// makes somebody a Circle In-Charge, that person opens the app, and it still
/// shows them as a plain member until the next Supabase token refresh happens
/// to fire an auth event — the fifteen to twenty minutes the owner reported,
/// not a disposal race.
///
/// Two things close it, and both are needed:
///   · `refreshOnChange` below, with patch 182 publishing the table — a change
///     made while the person is looking at the screen arrives in under a
///     second;
///   · `didChangeAppLifecycleState` in `app.dart` — the app re-asks on resume,
///     which covers a dropped socket and the case where they were told to go
///     and look.
@riverpod
class CurrentProfile extends _$CurrentProfile {
  @override
  Future<Profile?> build() async {
    // Re-fetch whenever auth changes, so signing out clears the cached role.
    ref.watch(authStateProvider);

    final repo = ref.watch(authRepositoryProvider);

    // ⚠️ THE ONLY THING THAT HEARS SOMEBODY ELSE CHANGE YOUR ROW. Patch 182
    // publishes `profiles`; without both halves this is silent — a
    // subscription to an unpublished table connects, succeeds, and never
    // fires. `test/realtime_publication_test.dart` compares this call site
    // against the patch.
    //
    // ⚠️ FILTERED TO SELF. The Nazim may read every profile in his halqa, so
    // an unfiltered subscription would wake his phone on every member's every
    // change to re-fetch the one row he actually asked about. Realtime applies
    // RLS on top of this, so the filter is about noise, not about access.
    final id = repo.currentUserId;
    if (id != null) {
      refreshOnChange(ref, table: 'profiles', filter: eqFilter('id', id));
    }

    return repo.fetchCurrentProfile();
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> updateOwnDetails({String? fullName, String? phone}) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.updateOwnDetails(fullName: fullName, phone: phone);
    ref.invalidateSelf();
  }
}

/// Is somebody signed in on this device, regardless of the network?
///
/// ⚠️ THE QUESTION THE REDIRECT WAS NEVER ASKING, AND THE OFFLINE LOGOUT IS
/// WHAT THAT COST. Every "are they signed in" check went through
/// [currentProfile], which needs a round trip. The SESSION needs nothing — it
/// is restored from the keystore at launch — so the two answers come apart
/// exactly when the signal does, and the router read "I could not fetch the
/// profile" as "nobody is signed in".
///
/// `keepAlive` because `redirect` reads it without subscribing, and it watches
/// the auth stream so a sign-out is reflected rather than cached.
@Riverpod(keepAlive: true)
bool hasSession(HasSessionRef ref) {
  ref.watch(authStateProvider);
  return ref.watch(authRepositoryProvider).currentUserId != null;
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
      !async.hasError &&
      async.valueOrNull == null;
}
