import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/circle.dart';
import '../core/provider_cache.dart';

part 'circles_provider.g.dart';

/// Circles in use. Readable by every authenticated user — the join flow needs
/// the list before a member belongs anywhere. Only Nazim may write.
///
/// ACTIVE ONLY. Every consumer of this list is a picker or a dashboard, and a
/// retired circle must not be selectable — someone would register into it.
/// [archivedCircles] is the other half, for the Nazim's management screen.
@riverpod
class CirclesNotifier extends _$CirclesNotifier {
  @override
  Future<List<Circle>> build() async {
    // Survives a tab switch — see `cacheFor`.
    cacheFor(ref);
    final data = await supabase
        .from('circles')
        .select('*')
        .eq('is_active', true)
        .order('name');
    return (data as List)
        .map((e) => Circle.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> add(String name, String? description) async {
    await supabase.from('circles').insert({
      'name': name,
      'description': description,
    });
    _refresh();
  }

  Future<void> updateCircle(String id, String name, String? description) async {
    await supabase.from('circles').update({
      'name': name,
      'description': description,
    }).eq('id', id);
    // ⚠️ `circleById` TOO, NOT JUST THIS LIST. Renaming a circle used to call
    // `invalidateSelf()` alone, so the list updated and the DETAIL SCREEN kept
    // showing the old name until the app was restarted. `setActive` below
    // already invalidated all three; this method and `add` did not.
    _refresh(id);
  }

  /// Retire a circle, or bring one back.
  ///
  /// This is the app's delete. There is no hard delete path and there should
  /// not be: `pockets.circle_id` is ON DELETE CASCADE, so removing one circle
  /// takes its pockets, every member in them, and the attendance history that
  /// streaks are computed from.
  ///
  /// An RPC because `is_active` is not client-writable — 99b §2 revokes UPDATE
  /// on the column from every client role, so `set_circle_active()` gated on
  /// `is_nazim()` is the only path that exists.
  Future<void> setActive(String id, bool active) async {
    await supabase.rpc('set_circle_active', params: {
      'p_circle_id': id,
      'p_active': active,
    });
    _refresh(id);
  }

  /// Every provider that reads a circle. One list rather than three, so a
  /// future write cannot refresh two thirds of the screen.
  void _refresh([String? id]) {
    ref.invalidateSelf();
    ref.invalidate(archivedCirclesProvider);
    if (id != null) ref.invalidate(circleByIdProvider(id));
  }
}

/// Retired circles, newest name order. The Nazim's screen shows these below the
/// live ones so a retirement can be undone; nothing else reads this.
@riverpod
Future<List<Circle>> archivedCircles(ArchivedCirclesRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final data = await supabase
      .from('circles')
      .select('*')
      .eq('is_active', false)
      .order('name');
  return (data as List)
      .map((e) => Circle.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// One circle by id, for detail screens.
@riverpod
Future<Circle?> circleById(CircleByIdRef ref, String? circleId) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  if (circleId == null) return null;
  final data = await supabase
      .from('circles')
      .select('*')
      .eq('id', circleId)
      .maybeSingle();
  return data == null ? null : Circle.fromJson(data);
}
