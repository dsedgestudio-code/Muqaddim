import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import '../providers/notifications_provider.dart';
import 'cockpit_grid.dart';

/// The way into the notification inbox, as a cockpit tile.
///
/// ── ⚠️ WHY NOT A BELL IN THE HEADER ──────────────────────────────────────
///
/// That was tried and removed. The header is balanced around a centred date
/// capsule with the Bismillah beneath it; anything at the right margin — even
/// floated over a Stack so the pill stayed on axis — reads as weight on one
/// side of a symmetrical arrangement. The owner's verdict was that it
/// disturbed the geometry of the dashboard.
///
/// The cockpit is where this app already puts "things you can go and do", it
/// carries a count natively, and adding one tile changes nothing else on the
/// screen.
///
/// ── THE COUNT IS THE POINT ────────────────────────────────────────────────
///
/// `isAlert` is deliberately NOT set. Red is this app's colour for something
/// wrong or overdue, and an unread notification is neither — it is something
/// unlooked-at. The count alone says there is something there.
CockpitCardData notificationsCard(BuildContext context, WidgetRef ref) {
  final unread = ref.watch(unreadBadgeCountProvider);
  return CockpitCardData(
    label: 'Notifications',
    value: unread == 0 ? null : unread,
    subtitle: unread == 0 ? 'Nothing waiting' : 'Unread',
    icon: Icons.notifications_rounded,
    onTap: () => context.push(Routes.notifications),
  );
}
