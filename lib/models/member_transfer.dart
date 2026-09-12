/// One member being moved from one circle to another, or one pocket to another.
///
/// Comes out of `my_member_transfers()` (patch 190), which returns only what
/// the caller is party to — the Nazim, the In-Charge sending, or the In-Charge
/// receiving. `mt_select_parties` is what enforces that, not this class.
///
/// ⚠️ THE MEMBER BEING MOVED IS NOT A PARTY. The owner's ruling: he hears when
/// it actually happens, not while two In-Charges are discussing him. So a
/// transfer never appears on his own screens, and that is checked in the
/// patch's own rehearsal rather than left to the UI to remember.
class MemberTransfer {
  final String id;

  /// The person being moved.
  final String profileId;
  final String personName;

  /// Where they are now, and where they are going. Names, because the screen
  /// says "from سرکل جامع to سرکل محمدی" and an id says nothing.
  final String? fromName;
  final String? toName;

  final String? toCircleId;
  final String? toPocketId;

  /// True when this is a pocket → pocket move rather than circle → circle.
  /// Transfers are within a tier — the owner's ruling — so one flag says which.
  final bool isPocket;

  final String initiatedBy;

  /// ⚠️ A STORED COPY, NOT A JOIN. The receiving In-Charge cannot read the
  /// sending In-Charge's profile — `profiles_select_peers` covers his own
  /// circle and pocket, and the sender is in neither — so a join returned "An
  /// In-Charge" and the one fact he needed to act on was the one he could not
  /// get. Patch 190 stamps the name onto the row instead.
  final String senderName;

  final String status;
  final DateTime createdAt;

  const MemberTransfer({
    required this.id,
    required this.profileId,
    required this.personName,
    required this.fromName,
    required this.toName,
    required this.toCircleId,
    required this.toPocketId,
    required this.isPocket,
    required this.initiatedBy,
    required this.senderName,
    required this.status,
    required this.createdAt,
  });

  factory MemberTransfer.fromJson(Map<String, dynamic> j) => MemberTransfer(
        id: j['id'] as String,
        profileId: j['profile_id'] as String,
        personName: (j['person_name'] as String?) ?? 'Member',
        fromName: j['from_name'] as String?,
        toName: j['to_name'] as String?,
        toCircleId: j['to_circle_id'] as String?,
        toPocketId: j['to_pocket_id'] as String?,
        isPocket: (j['is_pocket'] as bool?) ?? false,
        initiatedBy: j['initiated_by'] as String,
        senderName: (j['sender_name'] as String?) ?? 'An In-Charge',
        status: (j['status'] as String?) ?? 'pending',
        createdAt: DateTime.parse(j['created_at'] as String),
      );

  /// The destination, whichever tier it is.
  String? get destinationId => toCircleId ?? toPocketId;

  /// True when [myScopeId] is the circle or pocket RECEIVING this person — the
  /// side that has to answer. The other side can only wait.
  bool incomingTo(String? myScopeId) =>
      myScopeId != null && destinationId == myScopeId;
}
