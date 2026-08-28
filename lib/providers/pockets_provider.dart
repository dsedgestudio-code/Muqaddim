import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/pocket.dart';

part 'pockets_provider.g.dart';

/// Pockets, scoped automatically by RLS.
///
/// ⚠️ CORRECTED FROM BUILD_03. The spec queries `pockets` with
/// `select('*, circles(name)')`. The embed works — `circle_id` is a real
/// foreign key — but `member_count` has NO column behind it:
///
///     42703 — column pockets.member_count does not exist
///
/// So every pocket would silently read "0 members". That matters specifically
/// because the Circle In-Charge's read-only pocket view is *exactly* name plus
/// member count (CLAUDE.md rule 17) — the one number on the screen would be
/// wrong on every row.
///
/// `pockets_view` supplies a live count of active pocket members plus a flat
/// `circle_name`, which [Pocket.fromJson] prefers over the nested embed.
///
/// The count respects RLS (the view is security_invoker), so it reflects what
/// the caller may see. For every role that has a pocket-list screen — Nazim,
/// Bazm IC, Circle IC — that is the correct number.
@riverpod
class PocketsNotifier extends _$PocketsNotifier {
  /// ACTIVE ONLY — see [archivedPockets] for the retired ones. Every consumer
  /// here is a list or a picker, and a retired pocket must not be selectable:
  /// the add-member form would otherwise let someone be filed into it.
  @override
  Future<List<Pocket>> build() async {
    final data = await supabase
        .from('pockets_view')
        .select('*')
        .eq('is_active', true)
        .order('name');

    return (data as List)
        .map((e) => Pocket.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Pockets grouped under one circle. Geographic grouping only — this grants
  /// the Circle In-Charge no authority over them (rule 17).
  Future<List<Pocket>> forCircle(String circleId) async {
    final data = await supabase
        .from('pockets_view')
        .select('*')
        .eq('circle_id', circleId)
        .eq('is_active', true)
        .order('name');
    return (data as List)
        .map((e) => Pocket.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Writes target the table; only Nazim may create a pocket.
  Future<void> add({
    required String circleId,
    required String name,
    String? description,
  }) async {
    await supabase.from('pockets').insert({
      'circle_id': circleId,
      'name': name,
      'description': description,
    });
    ref.invalidateSelf();
  }

  /// Nazim or Bazm In-Charge may edit a pocket.
  Future<void> updatePocket(String id, Map<String, dynamic> patch) async {
    await supabase.from('pockets').update(patch).eq('id', id);
    ref.invalidateSelf();
  }

  /// Retire a pocket, or bring one back. Nazim only.
  ///
  /// The app's delete, and the only one. A hard DELETE cascades to
  /// `org_members`, and from there to attendance — so retiring a pocket that
  /// ran for two years would erase two years of streaks.
  ///
  /// Note this is narrower than [updatePocket]: the Bazm In-Charge may rename
  /// any pocket (`pockets_update_bazm_nazim`) but cannot retire one, because
  /// 99b §2 makes `is_active` unwritable by any client and `set_pocket_active()`
  /// checks `is_nazim()`. Managing every pocket is not the same as deciding
  /// which ones exist.
  Future<void> setActive(String id, bool active) async {
    await supabase.rpc('set_pocket_active', params: {
      'p_pocket_id': id,
      'p_active': active,
    });
    ref.invalidateSelf();
    ref.invalidate(archivedPocketsProvider);
  }
}

/// Retired pockets. Read by the Nazim's Bazm screen so a retirement can be
/// undone; nothing else looks at these.
@riverpod
Future<List<Pocket>> archivedPockets(ArchivedPocketsRef ref) async {
  final data = await supabase
      .from('pockets_view')
      .select('*')
      .eq('is_active', false)
      .order('name');
  return (data as List)
      .map((e) => Pocket.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Pockets under a given circle, for the Circle In-Charge's read-only view.
@riverpod
Future<List<Pocket>> pocketsForCircle(PocketsForCircleRef ref, String circleId) {
  return ref.read(pocketsNotifierProvider.notifier).forCircle(circleId);
}
