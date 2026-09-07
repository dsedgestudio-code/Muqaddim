import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/provider_cache.dart';
import '../core/supabase_service.dart';

part 'nazim_id_provider.g.dart';

/// The sitting Nazim's profile id, for the office insignia.
///
/// ── ⚠️ WHY AN RPC AND NOT A QUERY ────────────────────────────────────────
///
/// The obvious version is `profiles?role=eq.nazim&select=id`. It returns an
/// empty list for every role except the Nazim himself, and returns it with
/// HTTP 200 — `profiles` RLS scopes reads to your own circle plus yourself,
/// and the Nazim belongs to no circle. Probed live across all seven accounts
/// before writing this:
///
///     nazim   → 1 row        circle/finance/library/member/other → []
///
/// So a client-side query would decide "there is no Nazim" for six roles out
/// of seven, confidently and silently, and the insignia would appear only on
/// his own screens. `nazim_id()` (patch 152) is a definer function that
/// answers the one question without opening his profile row to anybody.
///
/// ── CACHED, BECAUSE EVERY AVATAR ASKS ────────────────────────────────────
///
/// `Avatar.person` wraps every face in the app, so this is read once per face
/// rendered. `cacheFor` makes that one round trip for the whole screen and
/// nothing at all for the next three minutes.
///
/// Three minutes of staleness is the right trade here: the office changes
/// hands perhaps once a year, and the cost of being wrong is a shield on the
/// previous holder's face until the cache turns over.
@riverpod
Future<String?> nazimId(NazimIdRef ref) async {
  cacheFor(ref);
  final id = await supabase.rpc('nazim_id');
  return id as String?;
}
