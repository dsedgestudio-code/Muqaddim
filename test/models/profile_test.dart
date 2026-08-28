import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/profile.dart';

/// These getters ARE the access-control rules from CLAUDE.md, not conveniences.
/// If one silently flips, the result is a permissions bug that looks like a UI
/// bug. Pin them here.

Profile _p({
  String role = 'roofka',
  bool circleIc = false,
  bool bazmIc = false,
  bool pocketIc = false,
  String department = 'general',
  DateTime? handoverUntil,
}) =>
    Profile(
      id: 'id-1',
      fullName: 'Test User',
      role: role,
      isCircleIncharge: circleIc,
      isBazmIncharge: bazmIc,
      isPocketIncharge: pocketIc,
      department: department,
      handoverUntil: handoverUntil,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('role predicates', () {
    test('nazim and roofka are mutually exclusive', () {
      expect(_p(role: 'nazim').isNazim, isTrue);
      expect(_p(role: 'nazim').isRoofka, isFalse);
      expect(_p().isRoofka, isTrue);
      expect(_p().isNazim, isFalse);
    });

    test('department drives finance/library flags', () {
      expect(_p(department: 'finance').isFinanceRoofka, isTrue);
      expect(_p(department: 'library').isLibraryRoofka, isTrue);
      expect(_p().isFinanceRoofka, isFalse);
      expect(_p().isLibraryRoofka, isFalse);
    });
  });

  group('CLAUDE.md rule 17 — Circle IC has ZERO authority over pockets', () {
    test('circle IC cannot manage pocket members', () {
      expect(_p(circleIc: true).canManagePocketMembers, isFalse);
    });

    test('bazm IC, pocket IC and Nazim can', () {
      expect(_p(bazmIc: true).canManagePocketMembers, isTrue);
      expect(_p(pocketIc: true).canManagePocketMembers, isTrue);
      expect(_p(role: 'nazim').canManagePocketMembers, isTrue);
    });

    test('circle IC still manages circle members', () {
      expect(_p(circleIc: true).canManageCircleMembers, isTrue);
      expect(_p(bazmIc: true).canManageCircleMembers, isFalse);
    });
  });

  group('scoped access', () {
    test('canSubmitRudad covers Nazim and all three in-charges only', () {
      expect(_p(role: 'nazim').canSubmitRudad, isTrue);
      expect(_p(circleIc: true).canSubmitRudad, isTrue);
      expect(_p(bazmIc: true).canSubmitRudad, isTrue);
      expect(_p(pocketIc: true).canSubmitRudad, isTrue);
      expect(_p().canSubmitRudad, isFalse);
      // A department alone does not grant Rudad rights.
      expect(_p(department: 'finance').canSubmitRudad, isFalse);
    });

    test('finance and library screens are department-gated, Nazim exempt', () {
      expect(_p(department: 'finance').canViewFinance, isTrue);
      expect(_p(role: 'nazim').canViewFinance, isTrue);
      expect(_p(department: 'library').canViewFinance, isFalse);

      expect(_p(department: 'library').canViewLibrary, isTrue);
      expect(_p(role: 'nazim').canViewLibrary, isTrue);
      expect(_p(department: 'finance').canViewLibrary, isFalse);
    });
  });

  group('isRegularMember decides which dashboard loads', () {
    test('plain roofka is a regular member', () {
      expect(_p().isRegularMember, isTrue);
    });

    test('any in-charge or department disqualifies', () {
      expect(_p(circleIc: true).isRegularMember, isFalse);
      expect(_p(bazmIc: true).isRegularMember, isFalse);
      expect(_p(pocketIc: true).isRegularMember, isFalse);
      expect(_p(department: 'finance').isRegularMember, isFalse);
      expect(_p(department: 'library').isRegularMember, isFalse);
      expect(_p(role: 'nazim').isRegularMember, isFalse);
    });
  });

  group('handover window', () {
    test('null handover means not in handover', () {
      expect(_p().isInHandover, isFalse);
    });

    test('future timestamp is active, past is expired', () {
      final future = DateTime.now().add(const Duration(hours: 12));
      final past = DateTime.now().subtract(const Duration(hours: 1));
      expect(_p(handoverUntil: future).isInHandover, isTrue);
      expect(_p(handoverUntil: past).isInHandover, isFalse);
    });
  });

  group('fromJson', () {
    // Column names must match the live `profiles` table exactly.
    final row = {
      'id': 'uuid-1',
      'full_name': 'Ahmad',
      'phone': '+92300',
      'role': 'roofka',
      'is_circle_incharge': true,
      'is_bazm_incharge': false,
      'is_pocket_incharge': false,
      'department': 'general',
      'circle_id': 'circle-1',
      'pocket_id': null,
      'handover_until': null,
      'created_at': '2026-08-25T10:00:00Z',
    };

    test('parses a full row', () {
      final p = Profile.fromJson(row);
      expect(p.id, 'uuid-1');
      expect(p.fullName, 'Ahmad');
      expect(p.phone, '+92300');
      expect(p.isCircleIncharge, isTrue);
      expect(p.circleId, 'circle-1');
      expect(p.pocketId, isNull);
      expect(p.handoverUntil, isNull);
      expect(p.createdAt.year, 2026);
    });

    test('missing booleans and department fall back to safe defaults', () {
      final sparse = Map<String, dynamic>.from(row)
        ..remove('is_circle_incharge')
        ..remove('is_bazm_incharge')
        ..remove('is_pocket_incharge')
        ..remove('department');
      final p = Profile.fromJson(sparse);
      // Defaults must deny, never grant.
      expect(p.isCircleIncharge, isFalse);
      expect(p.isBazmIncharge, isFalse);
      expect(p.isPocketIncharge, isFalse);
      expect(p.department, 'general');
      expect(p.isRegularMember, isTrue);
    });

    test('parses a handover timestamp when present', () {
      final withHandover = Map<String, dynamic>.from(row)
        ..['handover_until'] = '2026-09-01T00:00:00Z';
      expect(Profile.fromJson(withHandover).handoverUntil, isNotNull);
    });

    test('toJson writes ONLY non-privilege fields', () {
      final j = Profile.fromJson(row).toJson();
      expect(j.keys, containsAll(<String>['full_name', 'phone']));

      // Authority is never client-writable. If any of these reappear here,
      // the app is transmitting a privilege-escalation payload — the database
      // rejects it, but it must never be sent. See supabase/01_hardening.sql.
      for (final forbidden in <String>[
        'role',
        'is_circle_incharge',
        'is_bazm_incharge',
        'is_pocket_incharge',
        'department',
        'circle_id',
        'pocket_id',
        'handover_until',
        'id',
        'created_at',
      ]) {
        expect(j.containsKey(forbidden), isFalse,
            reason: '$forbidden is authority and must not be client-writable');
      }
    });
  });
}
