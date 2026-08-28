import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/profile.dart';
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
  Future<Profile?> fetchCurrentProfile() async {
    final user = currentUser;
    if (user == null) return null;

    final data = await _client
        .from('profiles')
        .select('*')
        .eq('id', user.id)
        .maybeSingle();

    return data == null ? null : Profile.fromJson(data);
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

  /// Sign out.
  Future<void> signOut() => _client.auth.signOut();
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    AuthRepository(ref.watch(supabaseClientProvider));
