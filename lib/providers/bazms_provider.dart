import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/bazm.dart';

part 'bazms_provider.g.dart';

/// The Bazms, active only.
///
/// ACTIVE ONLY, for the same reason `circlesNotifier` is: every consumer is a
/// picker or a dashboard, and a retired Bazm must not be selectable — somebody
/// would appoint an In-Charge into it or move a pocket under it.
///
/// Read is open to any signed-in person (`bazms_select_all`), so this needs no
/// role guard. What a Bazm PRESIDES OVER is governed by the policies on those
/// tables, not by hiding its name.
@riverpod
class BazmsNotifier extends _$BazmsNotifier {
  @override
  Future<List<Bazm>> build() async {
    final data = await supabase
        .from('bazms')
        .select('*')
        .eq('is_active', true)
        .order('name');
    return (data as List)
        .map((e) => Bazm.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Create a Bazm. Nazim only — `bazms_insert_nazim` enforces it, and a
  /// non-Nazim caller gets an RLS refusal rather than a silent no-op.
  Future<void> add(String name, String? description) async {
    await supabase.from('bazms').insert({
      'name': name,
      'description': description,
    });
    ref.invalidateSelf();
  }

  /// Delete a Bazm that should not exist — one added by mistake.
  ///
  /// ── ⚠️ THROUGH THE RPC, NOT A DELETE ON THE TABLE ───────────────────────
  /// `bazms_delete_nazim` would permit the write directly, and every foreign
  /// key pointing at `bazms` is NO ACTION, so a Bazm with anything under it is
  /// already refused. But it is refused with `23503` and a constraint name, on
  /// a screen where the Nazim is fixing a typo. `delete_bazm()` (patch 186)
  /// makes the same checks first and raises a sentence naming what is in the
  /// way — which pocket, how many programmes — and that sentence is what the
  /// screen puts in front of him.
  ///
  /// ⚠️ THE NAZIM HIMSELF, AND NOBODY ELSE. Owner's instruction: not the Bazm
  /// In-Charge. A seat holder deleting his own seat is how an organisation
  /// loses a tier by accident, and he is the one person with a reason to.
  ///
  /// Throws on refusal. The caller shows the message — swallowing it here
  /// would leave a row that springs back with no explanation.
  Future<void> delete(String bazmId) async {
    await supabase.rpc('delete_bazm', params: {'p_bazm_id': bazmId});
    ref.invalidateSelf();
  }
}

/// One Bazm by id, for detail screens and for resolving an In-Charge's own.
@riverpod
Future<Bazm?> bazmById(BazmByIdRef ref, String? bazmId) async {
  if (bazmId == null) return null;
  final data =
      await supabase.from('bazms').select('*').eq('id', bazmId).maybeSingle();
  return data == null ? null : Bazm.fromJson(data);
}

/// How many Bazms exist — the number the leaderboard's Bazm board is gated on.
///
/// ⚠️ THE BAZM BOARD APPEARS ONLY AT TWO OR MORE. The owner's rule, and it is
/// the right one: ranking a single Bazm against nothing is not a standing, it
/// is a label. The pockets board INSIDE a Bazm is unaffected and always shows —
/// that ranking has always been meaningful.
@riverpod
Future<int> bazmCount(BazmCountRef ref) async {
  final bazms = await ref.watch(bazmsNotifierProvider.future);
  return bazms.length;
}
