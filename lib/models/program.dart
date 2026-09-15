/// Maps to the `programs` table — a single gathering.
///
/// AT MOST one of [circleId] / [pocketId] is set. Both null is an
/// ORGANISATION-WIDE programme held by the Nazim — `programs_one_source` (99v
/// §1) allows the third case, and before it did the Nazim could not log a
/// gathering at all, because a CHECK requiring circle XOR pocket refused one
/// that was neither.
///
/// [loggedByName] comes from the embedded `profiles(full_name)`.
/// `programs.logged_by` is a real foreign key, so PostgREST resolves it:
///     select('*, profiles(full_name)')
/// (Verified against the live schema — unlike `member_engagement`, which is
/// polymorphic and cannot be embedded. See [OrgMember].)
///
/// [rudadId] links the program to the monthly Rudad it was reported in. It is
/// null until that Rudad is created.
class Program {
  final String id;
  final String? circleId;
  final String? pocketId;

  /// `circle` | `pocket` | `bazm` | `org` — `programs.scope` (patch 129).
  ///
  /// ⚠️ THE IDS ALONE CANNOT TELL YOU THE SCOPE. A Bazm programme and the
  /// Nazim's org-wide programme BOTH have `circle_id` and `pocket_id` null,
  /// because the Bazm is a role rather than an entity (there is no `bazms`
  /// table — `uniq_one_bazm_incharge` allows exactly one In-Charge in the
  /// organisation, so there is no id to point at). This column is the only
  /// thing that distinguishes them, and the database enforces that it agrees
  /// with the ids via `programs_scope_matches_ids`.
  final String scope;
  final String loggedBy;
  final String loggedByName;   // joined
  final String? rudadId;
  final String name;
  final DateTime heldOn;

  /// ⚠️ DERIVED, NOT ENTERED — `attendance = marked records + [guestCount]`,
  /// kept true by the triggers in 99v §2. Writing it from a client is not
  /// forbidden, it is simply IGNORED: the BEFORE trigger overwrites whatever
  /// arrives. Nothing here should try to set it.
  ///
  /// It used to be a free INT. The pocket path overwrote it with the marked
  /// count while the circle path let the In-Charge type a figure with nobody
  /// named, so the headline number and the attendance records disagreed on
  /// every circle programme ever logged.
  final int attendance;

  /// People who came but are not on the app — the In-Charge's own count.
  ///
  /// This is the half that had nowhere to live before 99v. The real flow is
  /// tick the people you know, read the running total, then add the rest; with
  /// no column for the rest, the only way to record them was to type a bigger
  /// number, which destroyed the named marks.
  final int guestCount;

  final String? notes;
  final DateTime createdAt;

  const Program({
    required this.id,
    this.circleId,
    this.pocketId,
    this.scope = 'halqa',
    required this.loggedBy,
    required this.loggedByName,
    this.rudadId,
    required this.name,
    required this.heldOn,
    required this.attendance,
    this.guestCount = 0,
    this.notes,
    required this.createdAt,
  });

  bool get isPocketProgram  => pocketId != null;
  bool get isCircleProgram  => circleId != null;

  /// Held by the Bazm for all its pockets at once — not any one pocket, so
  /// it carries no `pocketId` and no pocket score or Rudad counts it.
  bool get isBazmProgram => scope == 'bazm';

  /// Held by the Nazim for the whole halqa rather than by one scope.
  ///
  /// ⚠️ NOT `scope == 'halqa'`, AND THE TEST SUITE CAUGHT WHY. [scope]
  /// defaults to `'halqa'`, so a circle programme constructed without one —
  /// which every existing caller does — would have reported itself as
  /// halqa-wide. (The value was `'org'` until patch 198; it always meant the
  /// halqa, which is why it was renamed.)
  /// A model that can contradict itself depending on what the caller
  /// remembered to pass is worse than one that derives what it can.
  ///
  /// So: no ids AND not a Bazm gathering. The ids rule out circle and pocket;
  /// the scope rules out the one other kind that also has no ids. The database
  /// enforces the same agreement from the other side
  /// (`programs_scope_matches_ids`, patch 129).
  bool get isOrgProgram =>
      circleId == null && pocketId == null && scope != 'bazm';

  /// How many of the total were named. The complement of [guestCount], and the
  /// number the attendance screen is actually editing.
  int get markedCount => attendance - guestCount;

  /// Whether this program has been rolled into a monthly Rudad yet.
  bool get isReported => rudadId != null;

  factory Program.fromJson(Map<String, dynamic> json) => Program(
    id:           json['id'] as String,
    circleId:     json['circle_id'] as String?,
    pocketId:     json['pocket_id'] as String?,
    // Defaulted rather than cast: a row read from a database where 129 has
    // not been applied has no such column, and reading it as an org-wide
    // programme is what every such row was before the patch existed.
    scope:        json['scope'] as String? ?? 'halqa',
    loggedBy:     json['logged_by'] as String,
    // Nested embed is the normal path; the flat column is accepted so a
    // hand-merged or view-sourced row parses too, rather than silently
    // rendering an empty name.
    loggedByName: (json['profiles'] as Map?)?['full_name'] as String?
                  ?? json['logged_by_name'] as String?
                  ?? '',
    rudadId:      json['rudad_id'] as String?,
    name:         json['name'] as String,
    heldOn:       DateTime.parse(json['held_on'] as String),
    attendance:   (json['attendance'] as num?)?.toInt() ?? 0,
    guestCount:   (json['guest_count'] as num?)?.toInt() ?? 0,
    notes:        json['notes'] as String?,
    createdAt:    DateTime.parse(json['created_at'] as String),
  );

  /// Insert/update payload. `id`, `created_at` and `logged_by_name` are
  /// server-owned or join-derived and are never written back.
  ///
  /// `logged_by` must equal the caller's own uid — the `prog_insert` policy
  /// requires it, and also that the circle/pocket falls inside the caller's
  /// scope, so a forged attribution is rejected by the database.
  ///
  /// ⚠️ `attendance` is DELIBERATELY ABSENT. It is derived from the marks plus
  /// [guestCount] and the BEFORE trigger overwrites anything sent, so writing
  /// it here would be a value that looks respected and is not.
  Map<String, dynamic> toJson() => {
    'circle_id':   circleId,
    'pocket_id':   pocketId,
    'scope':       scope,
    'logged_by':   loggedBy,
    'rudad_id':    rudadId,
    'name':        name,
    'held_on':     heldOn.toIso8601String().split('T').first,
    'guest_count': guestCount,
    'notes':       notes,
  };
}
