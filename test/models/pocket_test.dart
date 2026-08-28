import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/pocket.dart';
import 'package:muqaddim/models/org_member.dart';

/// The "joined for display" fields are the fragile part of these models:
/// there is no column behind them, so a wrong query shape degrades silently
/// (every pocket reads "0 members") instead of throwing. Pin both shapes.

void main() {
  group('Pocket.fromJson', () {
    test('reads the flat shape from pockets_view', () {
      final p = Pocket.fromJson({
        'id': 'p1',
        'circle_id': 'c1',
        'circle_name': 'Lahore Circle',
        'name': 'Model Town',
        'description': null,
        'member_count': 14,
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(p.circleName, 'Lahore Circle');
      expect(p.memberCount, 14);
      // No is_active in this row — a pocket must never read as retired by
      // accident, or it silently vanishes from every list.
      expect(p.isActive, isTrue);
    });

    test('a retired pocket parses as retired', () {
      final p = Pocket.fromJson({
        'id': 'p1',
        'circle_id': 'c1',
        'circle_name': 'Lahore Circle',
        'name': 'Model Town',
        'is_active': false,
        'member_count': 14,
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(p.isActive, isFalse);
      // Retiring hides the pocket; it does not empty it. The count is what the
      // confirmation dialog quotes back, so it has to survive.
      expect(p.memberCount, 14);
    });

    test('still reads the nested PostgREST embed shape', () {
      final p = Pocket.fromJson({
        'id': 'p1',
        'circle_id': 'c1',
        'circles': {'name': 'Lahore Circle'},
        'name': 'Model Town',
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(p.circleName, 'Lahore Circle');
      // No count available on the raw table — degrades to 0, never throws.
      expect(p.memberCount, 0);
    });

    test('flat column wins when both are present', () {
      final p = Pocket.fromJson({
        'id': 'p1',
        'circle_id': 'c1',
        'circle_name': 'From View',
        'circles': {'name': 'From Embed'},
        'name': 'Model Town',
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(p.circleName, 'From View');
    });

    test('missing circle name degrades to empty, not null crash', () {
      final p = Pocket.fromJson({
        'id': 'p1',
        'circle_id': 'c1',
        'name': 'Model Town',
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(p.circleName, '');
    });
  });

  group('OrgMember.fromJson', () {
    // org_members_view flattens member_engagement onto the row, so the model
    // parses it unchanged.
    final viewRow = {
      'id': 'm1',
      'profile_id': null,
      'member_type': 'pocket',
      'circle_id': null,
      'pocket_id': 'p1',
      'full_name': 'Bilal',
      'phone': null,
      'address': null,
      'dormant_email': 'bilal.dormant@muqaddim.local',
      'joined_date': '2026-03-01',
      'is_active': true,
      'notes': null,
      'streak': 6,
      'longest_streak': 11,
      'last_attended': '2026-08-20',
    };

    test('parses engagement columns from the view', () {
      final m = OrgMember.fromJson(viewRow);
      expect(m.streak, 6);
      expect(m.longestStreak, 11);
      expect(m.lastAttended, isNotNull);
    });

    test('pocket member with no app account is the normal case', () {
      final m = OrgMember.fromJson(viewRow);
      // CLAUDE.md rule 20: profile_id is nullable — handle it gracefully.
      expect(m.hasAppAccount, isFalse);
      expect(m.isPocketMember, isTrue);
      expect(m.isCircleMember, isFalse);
    });

    test('member with no engagement row defaults to zero, is not dropped', () {
      final noEngagement = Map<String, dynamic>.from(viewRow)
        ..remove('streak')
        ..remove('longest_streak')
        ..remove('last_attended');
      final m = OrgMember.fromJson(noEngagement);
      expect(m.streak, 0);
      expect(m.longestStreak, 0);
      expect(m.lastAttended, isNull);
      expect(m.fullName, 'Bilal');
    });

    test('circle member carries a profile and a circle', () {
      final m = OrgMember.fromJson({
        ...viewRow,
        'member_type': 'circle',
        'profile_id': 'prof-1',
        'circle_id': 'c1',
        'pocket_id': null,
      });
      expect(m.isCircleMember, isTrue);
      expect(m.hasAppAccount, isTrue);
    });
  });
}
