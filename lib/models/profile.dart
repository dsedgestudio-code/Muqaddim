/// Maps to the `profiles` table — everyone with an app account
/// (Nazim, all Roufka, and Circle members who registered).
///
/// Pocket members who have no app account live in `org_members` instead,
/// with a NULL `profile_id`. See [OrgMember].
class Profile {
  final String id;
  final String fullName;
  final String? phone;

  /// Public URL of their profile picture, or null.
  ///
  /// NULL is a normal state, not missing data — most members never set one,
  /// and every list already falls back to IconMedallion.initial().
  final String? avatarUrl;

  /// 'nazim' | 'roofka' | 'member'
  ///
  /// Three ranks, not two. `member` is someone who registered and belongs to a
  /// circle but has not been promoted; they are managed inside their circle and
  /// never appear in the Nazim's Roufka list. `roofka` is a promotion, and may
  /// carry no responsibility at all ("unassigned").
  final String role;

  /// Deactivated profiles keep their account but hold no authority — every
  /// `is_*()` helper in the database requires `is_active`.
  final bool isActive;

  final bool isCircleIncharge;
  final bool isBazmIncharge;
  final bool isPocketIncharge;
  final String department;       // 'general' | 'finance' | 'library'
  final String? circleId;
  final String? pocketId;
  /// Role-handover grace period. When a role changes hands the outgoing holder
  /// keeps access until this timestamp. NULL means no handover in progress.
  final DateTime? handoverUntil;
  final DateTime createdAt;

  const Profile({
    required this.id,
    required this.fullName,
    this.phone,
    this.avatarUrl,
    required this.role,
    this.isActive = true,
    required this.isCircleIncharge,
    required this.isBazmIncharge,
    required this.isPocketIncharge,
    required this.department,
    this.circleId,
    this.pocketId,
    this.handoverUntil,
    required this.createdAt,
  });

  /// True while this profile is inside its handover grace window.
  bool get isInHandover =>
    handoverUntil != null && handoverUntil!.isAfter(DateTime.now());

  // ── Rank ──────────────────────────────────────────────────────
  bool get isNazim  => role == 'nazim';

  /// Promoted. Appears in the Nazim's Roufka list, with or without a
  /// responsibility.
  bool get isRoofka => role == 'roofka';

  /// Registered and in a circle, but not promoted. Managed inside their circle;
  /// absent from the Nazim's list until promoted.
  bool get isMember => role == 'member';

  /// A Roufka who has been promoted but holds nothing yet — the "unassigned"
  /// state, and the pool the Nazim assigns responsibilities from.
  bool get isUnassignedRoofka =>
      isRoofka && !isAnyIncharge && department == 'general';

  // ── Departments ───────────────────────────────────────────────
  bool get isFinanceRoofka  => department == 'finance';
  bool get isLibraryRoofka  => department == 'library';

  // Can submit Rudad?
  bool get canSubmitRudad =>
    isNazim || isCircleIncharge || isBazmIncharge || isPocketIncharge;

  // Can view Finance screens?
  bool get canViewFinance => isNazim || isFinanceRoofka;

  // Can view Library screens?
  bool get canViewLibrary => isNazim || isLibraryRoofka;

  // Can manage circle members?
  bool get canManageCircleMembers => isNazim || isCircleIncharge;

  // Can manage pocket members?
  // Circle IC is deliberately absent — it has ZERO authority over pockets.
  bool get canManagePocketMembers => isNazim || isBazmIncharge || isPocketIncharge;

  // Has any leadership role?
  bool get isAnyIncharge =>
    isCircleIncharge || isBazmIncharge || isPocketIncharge;

  /// Nobody with a responsibility — an unpromoted member, or a Roufka who holds
  /// nothing yet. Both land on the member dashboard.
  bool get isRegularMember =>
    !isNazim && !isAnyIncharge && !isFinanceRoofka && !isLibraryRoofka;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id:                  json['id'] as String,
    fullName:            json['full_name'] as String,
    phone:               json['phone'] as String?,
    avatarUrl:           json['avatar_url'] as String?,
    role:                json['role'] as String,
    // Defaults to true: a row written before is_active existed is active.
    isActive:            (json['is_active'] as bool?) ?? true,
    isCircleIncharge:    (json['is_circle_incharge'] as bool?) ?? false,
    isBazmIncharge:      (json['is_bazm_incharge'] as bool?) ?? false,
    isPocketIncharge:    (json['is_pocket_incharge'] as bool?) ?? false,
    department:          (json['department'] as String?) ?? 'general',
    circleId:            json['circle_id'] as String?,
    pocketId:            json['pocket_id'] as String?,
    handoverUntil:       json['handover_until'] == null
                           ? null
                           : DateTime.parse(json['handover_until'] as String),
    createdAt:           DateTime.parse(json['created_at'] as String),
  );

  /// Fields this client is allowed to write back.
  ///
  /// Deliberately NOT a full serialisation. `role`, the In-Charge flags,
  /// `department`, `circle_id`, `pocket_id` and `handover_until` are authority,
  /// and authority is never client-writable: role changes go through the
  /// `assign_role()` RPC (CLAUDE.md rule 10), and handover is stamped by the
  /// database clock.
  ///
  /// The database enforces this independently — `UPDATE` on `profiles` is
  /// granted only on `full_name` and `phone`, with a trigger backstop — so a
  /// forged payload is rejected server-side. This method exists so the app
  /// never sends one in the first place.
  Map<String, dynamic> toJson() => {
    'full_name':  fullName,
    'phone':      phone,
    // Writable ONLY because 99s §3a extends the column grant to it. `profiles`
    // is granted UPDATE column by column, and 99 / 99g re-issue that grant as
    // `(full_name, phone)` — which REPLACES it. If either is ever replayed
    // without re-running 99s, this line starts failing with a permission error
    // on a column the app can plainly read. 99s §4 checks for exactly that.
    'avatar_url': avatarUrl,
  };
}
