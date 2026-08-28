import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/notifications_provider.dart';

/// The badge decides whether someone opens the app to do something. Two ways it
/// goes wrong: it shows a number for something that is not there, or it stays
/// lit after the thing has been dealt with. Both teach people to ignore it.

AppNotification _n({
  String type = 'rudad_reminder',
  bool read = false,
}) =>
    AppNotification.fromJson({
      'id': 'n-$type-$read',
      'title': 'Rudad due',
      'body': 'Your report has not been filed yet.',
      'type': type,
      'is_read': read,
      'created_at': '2026-08-26T09:00:00Z',
      'data': {'month': 7, 'year': 2026},
    });

void main() {
  group('AppNotification', () {
    test('every rudad type counts towards the Rudad badge', () {
      // Both kinds land on the same tab: a reminder to file, and a report
      // filed by someone below you. Opening Rudad answers either.
      expect(_n(type: 'rudad_reminder').isRudad, isTrue);
      expect(_n(type: 'rudad_submitted').isRudad, isTrue);
    });

    test('an unrelated notification does not', () {
      // A badge on Rudad for something that is not a Rudad sends the user to
      // the wrong screen, where nothing explains it.
      expect(_n(type: 'expense_flagged').isRudad, isFalse);
      expect(_n(type: 'achievement').isRudad, isFalse);
    });

    test('the payload survives so the reminder knows its period', () {
      final n = _n();
      expect(n.data?['month'], 7);
      expect(n.data?['year'], 2026);
    });

    test('a row with no data parses rather than throwing', () {
      final n = AppNotification.fromJson({
        'id': 'n-1',
        'title': 'x',
        'body': 'y',
        'type': 'rudad_submitted',
        'is_read': false,
        'created_at': '2026-08-26T09:00:00Z',
      });
      expect(n.data, isNull);
      expect(n.isRudad, isTrue);
    });

    test('is_read defaults to false when the column is absent', () {
      // An unread notification that parsed as read would never badge at all —
      // silent, and the worst direction to fail.
      final n = AppNotification.fromJson({
        'id': 'n-1',
        'title': 'x',
        'body': 'y',
        'type': 'rudad_reminder',
        'created_at': '2026-08-26T09:00:00Z',
      });
      expect(n.isRead, isFalse);
    });
  });
}
