import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/profile.dart';
import '../profile_cache.dart';
import '../supabase_service.dart';

part 'auth_repository.g.dart';

/// Data-layer access for authentication and profile management.
///
/// Every Supabase query related to the signed-in user's profile lives here.
/// Providers call these methods instead of writing raw queries inline, so a
/// schema change touches one file rather than scattering across the state layer.
class AuthRepository {
  final SupabaseClient _client;

  const AuthRepository(this._client);

  /// The currently signed-in Supabase user, or null.
  User? get currentUser => _client.auth.currentUser;

  /// The signed-in user's id, or null.
  String? get currentUserId => currentUser?.id;

  /// Auth state change stream — sign in, sign out, token refresh.
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  /// Fetch the profile for the signed-in user.
  ///
  /// Returns null when signed out, or when the auth account has no profile row
  /// (possible if the profile was removed but the account was not).
  ///
  /// ── ⚠️ "NO PROFILE" AND "COULD NOT ASK" ARE DIFFERENT ANSWERS ───────────
  ///
  /// They used to arrive as the same one. With no network this threw, the
  /// provider went to an error state, and `router.dart` read the absent value
  /// as signed-out and sent the person to /login — where signing in also needs
  /// the network. The session was fine the whole time; it lives in the
  /// keystore. Only the profile was missing.
  ///
  /// So a TRANSPORT failure falls back to [ProfileCache] and the person carries
  /// on offline, while a refusal the server actually issued still rethrows.
  /// The split is the same one `OfflineQueueService.insertOrQueue` makes, for
  /// the same reason: a `PostgrestException` means the server looked at the
  /// request and said no, and pretending otherwise hides a real fault behind a
  /// stale answer.
  Future<Profile?> fetchCurrentProfile() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final data = await _client
          .from('profiles')
          .select('*')
          .eq('id', user.id)
          .maybeSingle();

      if (data == null) {
        // ⚠️ AN ANSWER, NOT A FAILURE. The server looked and there is no row —
        // the waiting state. Keeping a cached profile here would leave a
        // withdrawn member holding their old role offline for ever.
        await ProfileCache.forget(user.id);
        return null;
      }

      await ProfileCache.save(user.id, data);
      return Profile.fromJson(data);
    } on PostgrestException {
      rethrow;
    } on AuthException {
      rethrow;
    } catch (_) {
      // ClientException, SocketException, TimeoutException — nobody answered.
      final cached = ProfileCache.read(user.id);
      if (cached != null) return cached;
      rethrow;
    }
  }

  /// Update the fields a user may actually change (full_name, phone).
  ///
  /// The database agrees independently: UPDATE on `profiles` is granted on
  /// those two columns only, with a trigger backstop.
  Future<void> updateOwnDetails({String? fullName, String? phone}) async {
    final user = currentUser;
    if (user == null) return;

    final patch = <String, dynamic>{
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
    };
    if (patch.isEmpty) return;

    await _client.from('profiles').update(patch).eq('id', user.id);
  }

  /// Sign in with email and password.
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) =>
      _client.auth.signInWithPassword(email: email, password: password);

  /// Send a password-reset link to [email].
  ///
  /// ⚠️ IT DOES NOT SAY WHETHER THE ACCOUNT EXISTS, AND MUST NOT. Supabase
  /// returns success either way, and the UI is written to match: telling a
  /// stranger "no account with that address" turns this form into a way to
  /// enumerate every member of the organisation.
  ///
  /// BUILD_18 item 35 also asks for OTP and magic-link sign-in. Those need a
  /// deep-link handler and a Supabase redirect URL configured for the Android
  /// and iOS bundles — a build-config change, not a Dart one. This is the half
  /// that works today with no configuration, and it is the half that gets
  /// somebody back into a locked account.
  Future<void> sendPasswordReset(String email) =>
      _client.auth.resetPasswordForEmail(email.trim());

  /// Sign out.
  ///
  /// ⚠️ THE CACHED PROFILE GOES WITH THE SESSION. One phone gets handed
  /// around; leaving the last person's name, role and halqa on disk would let
  /// the next person open the app offline as them.
  Future<void> signOut() async {
    await ProfileCache.clear();
    await _client.auth.signOut();
  }
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    AuthRepository(ref.watch(supabaseClientProvider));
