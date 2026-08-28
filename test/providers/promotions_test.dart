import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/promotions_provider.dart';

/// The pocket → circle promotion request, as it arrives from PostgREST.
///
/// The parsing is where this can break quietly: three embedded tables supply
/// the display names, and any of them can come back null after a rename or a
/// delete between proposing and reviewing. A throw here would take down the
/// Circle In-Charge's whole decision screen, so every label falls back.

Map<String, dynamic> _row({
  Object? member = const {'full_name': 'Bilal Ahmed'},
  Object? pocket = const {'name': 'Gulshan Pocket'},
  Object? circle = const {'name': 'North Circle'},
  String status = 'pending',
}) =>
    {
      'id': 'req-1',
      'org_member_id': 'om-1',
      'from_pocket_id': 'pk-1',
      'to_circle_id': 'c-1',
      'initiated_by': 'prof-1',
      'status': status,
      'created_at': '2026-08-26T09:15:00.000Z',
      'org_members': member,
      'pockets': pocket,
      'circles': circle,
    };

void main() {
  group('PromotionRequest.fromJson', () {
    test('parses a full row', () {
      final r = PromotionRequest.fromJson(_row());

      expect(r.id, 'req-1');
      expect(r.orgMemberId, 'om-1');
      expect(r.memberName, 'Bilal Ahmed');
      expect(r.fromPocketId, 'pk-1');
      expect(r.fromPocketName, 'Gulshan Pocket');
      expect(r.toCircleId, 'c-1');
      expect(r.toCircleName, 'North Circle');
      expect(r.isPending, isTrue);
      expect(r.createdAt.year, 2026);
    });

    test('a missing embed falls back instead of throwing', () {
      final r = PromotionRequest.fromJson(
        _row(member: null, pocket: null, circle: null),
      );

      expect(r.memberName, 'Unknown');
      expect(r.fromPocketName, 'their pocket');
      expect(r.toCircleName, 'the circle');
      // The ids still resolve — they are columns, not embeds, so the decision
      // itself is unaffected by a missing label.
      expect(r.orgMemberId, 'om-1');
      expect(r.toCircleId, 'c-1');
    });

    test('only pending requests count as pending', () {
      expect(PromotionRequest.fromJson(_row(status: 'accepted')).isPending,
          isFalse);
      expect(PromotionRequest.fromJson(_row(status: 'rejected')).isPending,
          isFalse);
    });
  });
}
