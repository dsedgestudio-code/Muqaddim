/// Somebody who has registered, chosen this halqa, and is in nothing yet.
///
/// Comes out of `waiting_members()` (patch 187), which is Nazim-only, read
/// only, and returns no request id — so nothing here can be used to accept
/// anybody into a circle. That stays the In-Charge's, and CLAUDE.md's rule
/// that the Nazim never sees join requests is intact: this says somebody is
/// waiting and which circle they asked for, not that there is a request to
/// action.
class WaitingMember {
  final String profileId;
  final String fullName;
  final String? phone;

  /// `member` or `roofka`. Somebody can be a Rufqa and still unplaced — that
  /// is exactly the person the Nazim is looking for when he needs a Circle
  /// In-Charge and has none.
  final String rank;

  /// When they made an account.
  final DateTime registeredAt;

  /// The circle they asked to join, if they asked. Null is common and not an
  /// error: a person who has picked a halqa but not yet a circle is waiting
  /// just as much as one who has.
  final String? askedFor;
  final DateTime? askedAt;

  /// The pending request, when there is one.
  ///
  /// ⚠️ THIS IS THE ONE DOOR. The owner's ruling: the Nazim may ACCEPT a
  /// waiting person into the circle they asked for, from this screen and from
  /// no other. He still cannot read `circle_join_requests` — RLS refuses him
  /// the table — so this single id, for one person in his own halqa, is the
  /// whole of what he is given. Null when they have picked a halqa but not yet
  /// a circle: there is nothing to accept them into, and the screen shows no
  /// button.
  ///
  /// ⚠️ ACCEPT ONLY. There is no decline here and there must not be: turning
  /// somebody away is a judgement about a person and stays with the In-Charge
  /// who knows them.
  final String? requestId;

  const WaitingMember({
    required this.profileId,
    required this.fullName,
    required this.phone,
    required this.rank,
    required this.registeredAt,
    required this.askedFor,
    required this.askedAt,
    required this.requestId,
  });

  factory WaitingMember.fromJson(Map<String, dynamic> j) => WaitingMember(
        profileId: j['profile_id'] as String,
        fullName: (j['full_name'] as String?) ?? 'Member',
        phone: j['phone'] as String?,
        rank: (j['rank'] as String?) ?? 'member',
        registeredAt: DateTime.parse(j['registered_at'] as String),
        askedFor: j['asked_for'] as String?,
        askedAt: j['asked_at'] == null
            ? null
            : DateTime.parse(j['asked_at'] as String),
        requestId: j['request_id'] as String?,
      );

  /// True when there is a circle waiting to be accepted into.
  bool get canBeAccepted => requestId != null && askedFor != null;

  bool get isRoofka => rank == 'roofka';

  /// The clock the queue is ordered by: when they asked for a circle if they
  /// did, otherwise when they arrived.
  DateTime get waitingSince => askedAt ?? registeredAt;

  /// ⚠️ WHOLE DAYS, AND NEVER NEGATIVE. A row whose timestamp is a few seconds
  /// in the future — clock skew between the phone and the database, which is
  /// ordinary — would otherwise render "-1 days".
  int get daysWaiting {
    final d = DateTime.now().difference(waitingSince).inDays;
    return d < 0 ? 0 : d;
  }
}
