/// Maps to the `org_members` table — every organisation member, whether or not
/// they have an app account.
///
/// [profileId] is NULL for pocket members added manually by a Bazm or Pocket
/// In-Charge who never installed the app. Handle that NULL everywhere: it is
/// the normal case for pockets, not an error.
///
/// `streak`, `longestStreak` and `lastAttended` do NOT live on this table —
/// they come from `member_engagement`, keyed by (entity_type, entity_id).
/// That link is polymorphic with no foreign key, so PostgREST cannot embed it;
/// providers fetch engagement separately and merge it into the row map before
/// calling [fromJson].
///
/// Note there is deliberately no `toJson()`. An insert payload is not this
/// model: `id` is server-generated and the engagement fields belong to another
/// table entirely, so writing them back would be wrong. Providers build the
/// insert map explicitly.
///
/// The table also holds `dormant_email` and `dormant_password` for accounts
/// that have not been activated. They are intentionally absent here — never
/// select them into the client. See the note in the providers.
class OrgMember {
  final String id;
  final String? profileId;       // NULL for pocket members without app accounts
  final String memberType;       // 'circle' | 'pocket' — WHERE they belong

  /// Jamiyat rank — 'rufaqa' | 'karkunan' | 'shaheen' | 'member'.
  ///
  /// Distinct from [memberType], which says where someone sits, and from
  /// ceremonial titles, which are display only. This is what the Rudad
  /// templates count by: a circle report autofills Rufaqa and Karkunan totals,
  /// a pocket report autofills Shaheen and Member totals.
  ///
  /// Defaults to 'member' — the broadest rank, and the one that keeps the
  /// counts conservative rather than inventing Rufaqa nobody appointed.
  final String rank;
  final String? circleId;
  final String? pocketId;
  final String fullName;
  final String? phone;
  final String? address;
  final DateTime? joinedDate;
  final bool isActive;
  final String? notes;
  // Engagement (joined from member_engagement)
  final int streak;
  final int longestStreak;
  final DateTime? lastAttended;

  const OrgMember({
    required this.id,
    this.profileId,
    required this.memberType,
    this.rank = 'member',
    this.circleId,
    this.pocketId,
    required this.fullName,
    this.phone,
    this.address,
    this.joinedDate,
    required this.isActive,
    this.notes,
    this.streak = 0,
    this.longestStreak = 0,
    this.lastAttended,
  });

  bool get isPocketMember  => memberType == 'pocket';
  bool get isCircleMember  => memberType == 'circle';

  /// Display label for the rank.
  String get rankLabel => switch (rank) {
        'rufaqa'   => 'Rufaqa',
        'karkunan' => 'Karkunan',
        'shaheen'  => 'Shaheen',
        _          => 'Member',
      };
  bool get hasAppAccount   => profileId != null;

  factory OrgMember.fromJson(Map<String, dynamic> json) => OrgMember(
    id:            json['id'] as String,
    profileId:     json['profile_id'] as String?,
    memberType:    json['member_type'] as String,
    rank:          json['rank'] as String? ?? 'member',
    circleId:      json['circle_id'] as String?,
    pocketId:      json['pocket_id'] as String?,
    fullName:      json['full_name'] as String,
    phone:         json['phone'] as String?,
    address:       json['address'] as String?,
    joinedDate:    json['joined_date'] != null
                   ? DateTime.parse(json['joined_date'] as String) : null,
    isActive:      (json['is_active'] as bool?) ?? true,
    notes:         json['notes'] as String?,
    streak:        (json['streak'] as num?)?.toInt() ?? 0,
    longestStreak: (json['longest_streak'] as num?)?.toInt() ?? 0,
    lastAttended:  json['last_attended'] != null
                   ? DateTime.parse(json['last_attended'] as String) : null,
  );
}
