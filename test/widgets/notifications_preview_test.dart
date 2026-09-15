@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/notifications_screen.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/providers/notifications_provider.dart';
import '../support/preview_fonts.dart';

/// The inbox, in the three states it has.
///
/// ── ⚠️ WHY IT EXISTS ──────────────────────────────────────────────────────
///
/// Push was the only delivery path in this app, so a notification that arrived
/// while the phone was off was gone permanently. This screen is the recovery,
/// and a screen nobody has LOOKED at is a screen nobody has reviewed — the
/// same gap the Nazim-e-Ilaqa board sat in for a week.
///
/// The fixtures are shaped exactly like `in_app_notifications` rows and cover
/// every `type` any trigger can write, so the icon and tint decisions in
/// `_iconFor` / `_tintFor` are visible rather than asserted.
class _Me extends CurrentProfile {
  @override
  Future<Profile?> build() async => Profile(
        id: 'me-1',
        fullName: 'محمد حسان افتخار',
        halqaId: 'h1',
        role: 'roofka',
        isCircleIncharge: true,
        isBazmIncharge: false,
        isPocketIncharge: false,
        department: 'general',
        createdAt: DateTime(2026, 1, 1),
      );
}

void main() {
  setUpAll(loadPreviewFonts);

  // ⚠️ A FIXED CLOCK. `_ago()` renders "3h ago" against DateTime.now(), so
  // real timestamps would move these goldens every hour — the exact rot
  // `DashboardHeader.now` was added to stop.
  final now = DateTime(2026, 9, 15, 18, 30);

  AppNotification n(
    String type,
    String title,
    String body, {
    required Duration ago,
    bool read = false,
  }) =>
      AppNotification(
        id: '$type-$ago',
        title: title,
        body: body,
        type: type,
        isRead: read,
        createdAt: now.subtract(ago),
      );

  final full = <AppNotification>[
    n('rudad_reminder', 'Rudad due',
        'Your circle report for the first half of September has not been filed.',
        ago: const Duration(minutes: 8)),
    n('nudge', 'ناظم پاپوش sent a nudge',
        'Please mark attendance for Thursday before the Rudad closes.',
        ago: const Duration(hours: 3)),
    n('problem_report', 'Farooq Zafar reported a problem',
        'The Qibla compass spins when I open it indoors.',
        ago: const Duration(hours: 9)),
    n('wall_post', 'New on the circle wall',
        'Tarbiati session moved to Saturday, 4pm at the Markaz.',
        ago: const Duration(days: 1), read: true),
    n('circle_approved', 'You joined سرکل مکی',
        'Your request was approved by the in-charge.',
        ago: const Duration(days: 3), read: true),
    n('wall_rsvp', '12 answered your post',
        'Dawati programme — nine coming, three cannot.',
        ago: const Duration(days: 5), read: true),
    n('year_in_review', 'Your year in review is ready',
        '2025 in numbers: 41 programmes, 1,830 prayers on time.',
        ago: const Duration(days: 9), read: true),
  ];

  Future<void> pump(
    WidgetTester tester, {
    required List<AppNotification> items,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = const Size(1170, 2200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentProfileProvider.overrideWith(_Me.new),
        notificationHistoryProvider.overrideWith((ref) async => items),
        // The badge count reads the unread provider, so it has to agree with
        // the list or the app bar shows "Mark all read" over nothing unread.
        unreadNotificationsProvider
            .overrideWith(() => _FixedUnread(items.where((i) => !i.isRead).toList())),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        home: NotificationsScreen(now: now),
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  testWidgets('the inbox — three unread, four read', (tester) async {
    await pump(tester, items: full, theme: buildAppTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/notifications_light.png'));
  });

  testWidgets('the inbox — dark', (tester) async {
    await pump(tester, items: full, theme: buildDarkTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/notifications_dark.png'));
  });

  testWidgets('nothing waiting, which is the good state', (tester) async {
    await pump(tester, items: const [], theme: buildAppTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/notifications_empty.png'));
  });
}

/// Stands in for the live socket-backed provider.
class _FixedUnread extends UnreadNotifications {
  _FixedUnread(this._items);
  final List<AppNotification> _items;

  @override
  Future<List<AppNotification>> build() async => _items;
}
