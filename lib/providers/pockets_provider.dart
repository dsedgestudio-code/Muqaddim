import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/pocket.dart';
import '../core/provider_cache.dart';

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
    // Survives a tab switch — see `cacheFor`.
    cacheFor(ref);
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
  ///
  /// [bazmId] is WHO WILL RUN IT — distinct from [circleId], which is only
  /// WHERE IT IS. Optional, because a pocket can be created before the Bazm
  /// that will run it exists; but until it is set, no Bazm In-Charge can see
  /// the pocket at all, since every Bazm-scoped policy keys on it (patch 134).
  Future<void> add({
    required String circleId,
    required String name,
    String? description,
    String? bazmId,
  }) async {
    await supabase.from('pockets').insert({
      'circle_id': circleId,
      'name': name,
      'description': description,
      'bazm_id': bazmId,
    });
    _refresh();
  }

  /// Move a pocket under a Bazm, or out from under one.
  ///
  /// Goes through [updatePocket] rather than issuing its own write: that method
  /// already invalidates `pocketById` and `pocketsForCircle` as well as the
  /// list, and a second write path here would be a second place to forget them.
  ///
  /// ⚠️ EFFECTIVELY NAZIM ONLY, AND THE DATABASE IS WHAT DECIDES.
  /// `pockets_update_bazm_nazim` admits the Nazim and that pocket's OWN Bazm
  /// In-Charge (patch 134) — so an In-Charge could hand their own pocket away
  /// but never take one. Reassignment is structural, like creating a circle.
  Future<void> setBazm(String pocketId, String? bazmId) =>
      updatePocket(pocketId, {'bazm_id': bazmId});

  /// Nazim or Bazm In-Charge may edit a pocket.
  Future<void> updatePocket(String id, Map<String, dynamic> patch) async {
    await supabase.from('pockets').update(patch).eq('id', id);
    // ⚠️ `pocketById` AND `pocketsForCircle` TOO. This used to invalidate only
    // itself, so a renamed pocket kept its old name on the detail screen and in
    // its circle's list until the app restarted.
    _refresh(id);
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
    // ⚠️ `pocketById` MATTERS MOST HERE. The doc below says a retired pocket
    // must still resolve because THE DETAIL SCREEN IS WHERE RESTORE LIVES —
    // and that was the one provider this method did not refresh, so restoring
    // left the screen still saying "retired".
    _refresh(id);
  }

  /// Every provider that reads a pocket.
  void _refresh([String? id]) {
    ref.invalidateSelf();
    ref.invalidate(archivedPocketsProvider);
    ref.invalidate(pocketsForCircleProvider);
    if (id != null) ref.invalidate(pocketByIdProvider(id));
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
Future<List<Pocket>> pocketsForCircle(
    PocketsForCircleRef ref, String circleId) {
  return ref.read(pocketsNotifierProvider.notifier).forCircle(circleId);
}

/// One pocket, asked for as one pocket.
///
/// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
///
/// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
/// thing: read the whole list — the Nazim's read the archived list on top of
/// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
/// is the primary key. This is the query that was always available.
///
/// `circles_provider` has carried `circleById` in exactly this shape all
/// along; pockets simply never got the equivalent, so every caller improvised
/// the same scan.
///
/// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
/// `circle_name`, which the table has no columns for — reading the table
/// directly gives a pocket whose member count is always zero.
///
/// No `is_active` filter, deliberately. A retired pocket must still resolve:
/// the Nazim's detail screen is where Restore lives, and filtering here would
/// make retirement permanent by making the screen unreachable.
@riverpod
Future<Pocket?> pocketById(PocketByIdRef ref, String? pocketId) async {
  if (pocketId == null) return null;
  final data = await supabase
      .from('pockets_view')
      .select('*')
      .eq('id', pocketId)
      .maybeSingle();
  return data == null ? null : Pocket.fromJson(data);
}
