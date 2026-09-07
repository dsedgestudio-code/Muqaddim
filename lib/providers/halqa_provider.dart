import 'dart:math';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../core/supabase_service.dart';
import 'auth_provider.dart';

part 'halqa_provider.g.dart';

/// A halqa — the tenant. One Nazim runs one; an Ilaqa contains several.
class Halqa {
  final String id;
  final String name;
  final String? avatarUrl;

  const Halqa({required this.id, required this.name, this.avatarUrl});

  factory Halqa.fromJson(Map<String, dynamic> json) => Halqa(
        id: json['id'] as String,
        name: json['name'] as String,
        avatarUrl: json['avatar_url'] as String?,
      );
}

/// Somebody who may be handed the seat.
class Successor {
  final String id;
  final String fullName;

  /// `roofka` — a Rufqa of this halqa. `nazim` — a Nazim between seats.
  final String role;
  final String? avatarUrl;

  const Successor({
    required this.id,
    required this.fullName,
    required this.role,
    this.avatarUrl,
  });

  factory Successor.fromJson(Map<String, dynamic> json) => Successor(
        id: json['id'] as String,
        fullName: json['full_name'] as String,
        role: json['role'] as String,
        avatarUrl: json['avatar_url'] as String?,
      );

  bool get isUnassignedNazim => role == 'nazim';
}

/// The caller's own halqa, for headers and the handover screen.
///
/// Returns null for anyone who has none — a fresh registration, or a Nazim
/// between seats.
@riverpod
Future<Halqa?> myHalqa(MyHalqaRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final id = profile?.halqaId;
  if (id == null) return null;

  final row =
      await supabase.from('halqas').select('*').eq('id', id).maybeSingle();
  return row == null ? null : Halqa.fromJson(row);
}

/// Who this Nazim may hand his halqa to.
///
/// ⚠️ AN RPC, NOT A QUERY, AND THAT IS NOT A STYLE CHOICE. Half the answer is
/// invisible to a query: an unassigned Nazim has `halqa_id IS NULL`, and the
/// restrictive seal on `profiles` admits `can_see_halqa(halqa_id) OR id =
/// auth.uid()` — NULL satisfies neither. A `select()` here would return the
/// Rufqa half, look entirely healthy, and silently omit the very people the
/// design put on this list. See `eligible_successors()` in patch 159.
@riverpod
Future<List<Successor>> eligibleSuccessors(EligibleSuccessorsRef ref) async {
  final rows = await supabase.rpc('eligible_successors') as List<dynamic>;
  return rows
      .map((e) => Successor.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// The credentials of an account this app just created. Shown once, then gone.
class NewAccount {
  final String email;
  final String password;
  final String halqaName;

  const NewAccount({
    required this.email,
    required this.password,
    required this.halqaName,
  });
}

/// Founding halqas and moving the seat.
@riverpod
class HalqaAdmin extends _$HalqaAdmin {
  @override
  void build() {}

  /// Create a login for someone else, then make him the Nazim of a new halqa.
  ///
  /// ── WHY THE ACCOUNT IS MADE ON A THROWAWAY CLIENT ────────────────────────
  ///
  /// Creating an account for another person is normally an admin-API job, and
  /// the admin API needs the service_role key — which must never be inside an
  /// app anybody installs. The alternative is an ordinary sign-up, which this
  /// project already exposes to complete strangers, so it grants nothing new.
  ///
  /// ⚠️ BUT NOT ON [supabase]. `signUp` REPLACES THE CALLING CLIENT'S SESSION.
  /// Run on the app's own client, the Nazim would tap "Add Nazim" and find
  /// himself signed in as the man he just created, with his own session gone
  /// and no obvious way back. A second [SupabaseClient] has its own
  /// [GoTrueClient] and no persistence at all — supabase_flutter is what
  /// writes sessions to disk, and this instance is not it — so the new session
  /// exists for the length of this method and is discarded with the client.
  ///
  /// ⚠️ THE PASSWORD IS RETURNED, NOT STORED. It is never written anywhere,
  /// and the screen that receives it is the only place it will ever appear.
  Future<NewAccount> addNazim({
    required String fullName,
    required String email,
    required String halqaName,
  }) async {
    final password = _generatePassword();
    final scratch = SupabaseClient(supabaseUrl, supabaseAnonKey);

    try {
      final res = await scratch.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
      );
      final user = res.user;
      if (user == null) {
        throw const AuthException('The account was not created.');
      }

      // ⚠️ ON THE APP'S OWN CLIENT, because this is the NAZIM's action. The
      // function asks `is_nazim_of(my_halqa_id())`, and on the scratch client
      // `auth.uid()` is the brand-new account, which runs nothing.
      await supabase.rpc('add_nazim', params: {
        'p_profile_id': user.id,
        'p_halqa_name': halqaName.trim(),
      });

      return NewAccount(
        email: email.trim(),
        password: password,
        halqaName: halqaName.trim(),
      );
    } finally {
      await scratch.dispose();
    }
  }

  /// Hand this halqa to somebody else. The caller keeps the rank and loses the
  /// seat; the router sends him to the waiting screen on his next read.
  Future<void> handOver(String toProfileId) async {
    await supabase.rpc('hand_over_seat', params: {'p_to_profile': toProfileId});
    ref.invalidate(currentProfileProvider);
    ref.invalidate(eligibleSuccessorsProvider);
  }

  /// The unassigned Nazim's answer.
  ///
  /// `stillHere` puts him back in the halqa he handed over, as a Rufqa under
  /// its new Nazim. Otherwise [newHalqaName] founds him one of his own and he
  /// keeps the rank.
  Future<void> settle({required bool stillHere, String? newHalqaName}) async {
    await supabase.rpc('settle_seat', params: {
      'p_still_here': stillHere,
      'p_new_halqa_name': newHalqaName?.trim(),
    });
    ref.invalidate(currentProfileProvider);
    ref.invalidate(myHalqaProvider);
  }

  /// Rename the halqa, or change its picture. Its own Nazim only —
  /// `halqas_update_own`, and the column grant is (name, avatar_url).
  Future<void> updateHalqa(String id, {String? name, String? avatarUrl}) async {
    final patch = <String, dynamic>{
      if (name != null) 'name': name.trim(),
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    };
    if (patch.isEmpty) return;
    await supabase.from('halqas').update(patch).eq('id', id);
    ref.invalidate(myHalqaProvider);
  }
}

/// ⚠️ `Random.secure()`, NOT `Random()`. This password is the only credential
/// a new Nazim will ever have, it is shown once and never recoverable, and the
/// default generator is seeded predictably enough to reproduce.
///
/// The alphabet omits nothing for looks: it is what a person can read off a
/// screen and type into a phone without asking which character that was.
String _generatePassword() {
  const alphabet =
      'ABCDEFGHJKLMNPQRSTUVWXYZ' // no I, no O
      'abcdefghijkmnopqrstuvwxyz' // no l
      '23456789' // no 0, no 1
      '!@#\$%&*';
  final rng = Random.secure();
  return List.generate(16, (_) => alphabet[rng.nextInt(alphabet.length)])
      .join();
}

/// Every halqa a caller may see.
///
/// ⚠️ ONLY EVER MORE THAN ONE ROW FOR SOMEBODY WHO HAS NO HALQA. `halqas_select`
/// is `can_see_halqa(id) OR my_halqa_id() IS NULL`, so a placed member gets his
/// own and a registering stranger gets the list to choose from. That is what
/// makes this both the registration picker and safe to call from anywhere.
@riverpod
Future<List<Halqa>> allHalqas(AllHalqasRef ref) async {
  final rows = await supabase.from('halqas').select('*').order('name');
  return rows.map((e) => Halqa.fromJson(e)).toList();
}
