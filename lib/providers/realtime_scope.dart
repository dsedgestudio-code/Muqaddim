import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/realtime.dart';
import 'auth_provider.dart';

/// [refreshOnChange], scoped to the halqa this account is working in.
///
/// ── ⚠️ WHY AN UNFILTERED SUBSCRIPTION BECAME A BUG ────────────────────────
///
/// Several providers subscribed to a whole table on purpose, and said so: the
/// org-wide roster, the org-wide programme list, the Jamiat wall. Every one of
/// those comments was correct, because "org-wide" and "this halqa" were the
/// same set — the app had exactly one halqa and had never had two.
///
/// The tier ladder ended that. "Org-wide" now means every halqa in the
/// country, and an unfiltered subscription asks to be woken by all of them.
///
/// ⚠️ AND THE COST IS PAID PER SUBSCRIBER, NOT PER WRITE. Supabase authorises
/// every Postgres Changes event against every subscriber separately: one
/// insert with N subscribers costs N authorisation reads, processed on a
/// SINGLE thread, so more compute does not help. Supabase's own guidance is to
/// abandon Postgres Changes past roughly 3,000 subscribers on the same change.
///
/// A halqa is hundreds of people, not thousands — so filtering by halqa keeps
/// this app inside the mechanism it already uses, and a rewrite onto Broadcast
/// buys nothing. Unfiltered, the same tables blow through that ceiling at the
/// first few thousand accounts regardless of how many halqas they are spread
/// across. The filter is the difference between the two.
///
/// Returns without subscribing when the account has no halqa — a fresh
/// registration, a guest, a Nazim between seats, or a region head who is not
/// standing in one. None of them has these screens.
void refreshOnMyHalqaChange(Ref ref, {required String table}) {
  // ⚠️ `effectiveHalqaId`, NOT `halqaId`. See the getter: a head in a vacant
  // seat is reading that halqa's rows, and subscribing to his own would leave
  // him watching a screen that never moves.
  final halqa = ref.watch(currentProfileProvider).valueOrNull?.effectiveHalqaId;
  if (halqa == null) return;

  refreshOnChange(ref, table: table, filter: eqFilter('halqa_id', halqa));
}
