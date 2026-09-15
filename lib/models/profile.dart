/// Maps to the `profiles` table — everyone with an app account
/// (Nazim, all Rufqa, and Circle members who registered).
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
  /// never appear in the Nazim's Rufqa list. `roofka` is a promotion, and may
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

  /// Which Bazm this person runs, for a Bazm In-Charge (patch 130).
  ///
  /// ⚠️ EVERY BAZM-SCOPED POLICY KEYS ON THIS. `assign_role` refuses to appoint
  /// a Bazm In-Charge without one (patch 131), because a null here means they
  /// see no pockets, no programmes and no expenses — with nothing anywhere to
  /// explain why.
  final String? bazmId;
  /// Which halqa this person belongs to, or NULL.
  ///
  /// NULL is a real state with two meanings, both handled: a registration
  /// that has not picked one yet, and an UNASSIGNED NAZIM — a man who has
  /// handed his halqa over and holds the rank with no seat. See HALQA.md.
  final String? halqaId;
  final String? _assumedSeatId;

  /// The region this person HEADS. Set only on the Nazim-e-Ilaqa, who
  /// belongs to no halqa and so needs a column of his own to be placed.
  final String? ilaqaId;

  /// The halqa an unassigned Nazim handed over, so the waiting screen can
  /// ask whether he is still in it. NULL for everyone else.
  final String? formerHalqaId;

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
    this.bazmId,
    this.halqaId,
    String? assumedSeatId,
    this.ilaqaId,
    this.formerHalqaId,
    this.handoverUntil,
    required this.createdAt,
  }) : _assumedSeatId = assumedSeatId;

  /// True while this profile is inside its handover grace window.
  bool get isInHandover =>
    handoverUntil != null && handoverUntil!.isAfter(DateTime.now());

  // ── Rank ──────────────────────────────────────────────────────
  /// Head of the region, a tier above every Nazim. HALQA.md stage 3.
  bool get isIlaqaHead => role == 'nazim_ilaqa';

  /// ⚠️ TRUE WHILE HE IS STANDING IN A VACANT SEAT, TOO.
  ///
  /// The owner's model: when a halqa has no Nazim, the Nazim-e-Ilaqa does not
  /// visit it with special powers — he SITS IN THE SEAT and is its Nazim until
  /// one is appointed. So he gets the Nazim application entire, which is why
  /// this is the same flag rather than a second one.
  ///
  /// ⚠️ DISPLAY AND ROUTING ONLY. The database decides authority: the seat
  /// lives in `profiles.assumed_seat_id`, which only `take_seat()` may write,
  /// and every write is gated on `is_nazim_of()`. Lying here changes what the
  /// app draws and nothing about what it may reach.
  bool get isNazim  => role == 'nazim' || isActingNazim;

  /// The halqa seat this person is standing in, or null.
  ///
  /// ⚠️ NOT A SESSION. REST is stateless, so the claim lives in a column
  /// between calls. `main()` clears it on every launch — the owner's rule is
  /// that every launch starts at the region — so a crash leaves it set only
  /// while the app is closed.
  String? get assumedSeatId => _assumedSeatId;

  bool get isActingNazim => _assumedSeatId != null;

  /// The halqa whose rows this account is actually working in: the seat if it
  /// holds one, otherwise its own.
  ///
  /// ⚠️ THE CLIENT-SIDE MIRROR OF `my_halqa_id()`, which is
  /// `COALESCE(assumed_seat_id, halqa_id)`. Realtime filters are built from
  /// this rather than from [halqaId]: a head standing in a vacant seat reads
  /// that halqa's rows, so subscribing to his OWN halqa would leave every
  /// screen he is looking at silently frozen — the failure shape this project
  /// already has three named ways of producing.
  String? get effectiveHalqaId => _assumedSeatId ?? halqaId;

  /// Promoted. Appears in the Nazim's Rufqa list, with or without a
  /// responsibility.
  bool get isRoofka => role == 'roofka';

  /// Registered and in a circle, but not promoted. Managed inside their circle;
  /// absent from the Nazim's list until promoted.
  bool get isMember => role == 'member';

  /// Signed up, and does not want a circle. `103` §1.
  ///
  /// ⚠️ A PERMANENT AND LEGITIMATE STATE, not a member who has failed to
  /// finish joining. A guest may join a circle whenever they like and is never
  /// asked to — see `become_guest()` and `guest_become_member()`.
  ///
  /// They are deliberately absent from every roster, list, leaderboard and
  /// count in the organisation. The Library In-Charge meets a guest through a
  /// request they filed, never through a list of guests.
  bool get isGuest => role == 'guest';

  /// A Rufqa who has been promoted but holds nothing yet — the "unassigned"
  /// state, and the pool the Nazim assigns responsibilities from.
  bool get isUnassignedRoofka =>
      isRoofka && !isAnyIncharge && department == 'general';


  /// Whether he actually RUNS a halqa, as opposed to merely holding the rank.
  ///
  /// ⚠️ THIS, NOT [isNazim], IS WHAT GRANTS THE NAZIM SCREENS. The database
  /// draws the same line — `is_nazim_of()` is false for a Nazim with no halqa
  /// and every one of the 71 sealed policies reads it — so a rank-holding
  /// ex-Nazim routed to `/nazim` would meet a dashboard of empty lists and
  /// permission errors rather than an explanation.
  bool get isSeatedNazim => isNazim && halqaId != null;

  /// A Nazim between seats. The waiting screen asks him where he is.
  bool get isUnassignedNazim => isNazim && halqaId == null;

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

  /// May search the roster and the programme register.
  ///
  /// ⚠️ BUILD_18 item 28 — this was ungated, so every signed-in person could
  /// search people and programmes. RLS narrowed the ROWS, so nothing leaked;
  /// what was wrong is that an ordinary member has no reason to be handed a
  /// directory of the organisation, and the owner's instruction is that the
  /// org-wide view belongs to the Nazim with an In-Charge's search confined to
  /// their own scope.
  ///
  /// The scoping itself is still RLS's job — a Circle In-Charge's query returns
  /// their circle because `om_select_*` says so, not because this getter says
  /// so. This only decides who gets the box at all.
  bool get canSearchPeople => isNazim || isAnyIncharge;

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
    bazmId:              json['bazm_id'] as String?,
    halqaId:             json['halqa_id'] as String?,
    assumedSeatId:       json['assumed_seat_id'] as String?,
    ilaqaId:             json['ilaqa_id'] as String?,
    formerHalqaId:       json['former_halqa_id'] as String?,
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
