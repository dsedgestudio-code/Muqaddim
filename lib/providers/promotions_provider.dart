import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';

part 'promotions_provider.g.dart';

/// The pocket → circle promotion flow, both ends of it.
///
/// This is the one place where the Bazm track and the Circle track touch, so
/// it lives in its own file rather than inside either side's provider — Bazm
/// proposes, Circle decides, and neither has to import the other.
///
/// The asymmetry is the point (CLAUDE.md rules 17 and 18): the Bazm In-Charge
/// runs every pocket but has no authority to place anyone in a circle, so this
/// writes a REQUEST and stops. Only the receiving Circle In-Charge can complete
/// it.

/// A pending request to move a pocket member into a circle.
///
/// Light record rather than a full model — BUILD_02 defines none, and the shape
/// is used on exactly two screens.
class PromotionRequest {
  final String id;
  final String orgMemberId;
  final String memberName;
  final String fromPocketId;
  final String fromPocketName;
  final String toCircleId;
  final String toCircleName;
  final String status; // pending | accepted | rejected
  final DateTime createdAt;

  const PromotionRequest({
    required this.id,
    required this.orgMemberId,
    required this.memberName,
    required this.fromPocketId,
    required this.fromPocketName,
    required this.toCircleId,
    required this.toCircleName,
    required this.status,
    required this.createdAt,
  });

  bool get isPending => status == 'pending';

  /// Every embedded name falls back rather than throwing. A pocket or circle
  /// can be renamed or deleted between the request and the review, and a
  /// missing label must not take the screen down with it.
  factory PromotionRequest.fromJson(Map<String, dynamic> json) =>
      PromotionRequest(
        id: json['id'] as String,
        orgMemberId: json['org_member_id'] as String,
        memberName:
            (json['org_members'] as Map?)?['full_name'] as String? ?? 'Unknown',
        fromPocketId: json['from_pocket_id'] as String,
        fromPocketName:
            (json['pockets'] as Map?)?['name'] as String? ?? 'their pocket',
        toCircleId: json['to_circle_id'] as String,
        toCircleName:
            (json['circles'] as Map?)?['name'] as String? ?? 'the circle',
        status: json['status'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

/// Pending promotion requests.
///
/// No filter by circle and none is needed: `ptc_select` returns everything to
/// the Bazm In-Charge (they proposed it all) and only `to_circle_id =
/// my_circle_id()` to a Circle In-Charge. Filtering again in Dart would put
/// that rule in a second place where it can drift.
@riverpod
Future<List<PromotionRequest>> promotionRequests(
    PromotionRequestsRef ref) async {
  final data = await supabase
      .from('pocket_to_circle_requests')
      .select('*, org_members(full_name), pockets(name), circles(name)')
      .eq('status', 'pending')
      .order('created_at', ascending: false);

  return (data as List)
      .map((e) => PromotionRequest.fromJson(e as Map<String, dynamic>))
      .toList();
}

@riverpod
class PromotionActions extends _$PromotionActions {
  @override
  void build() {}

  /// Bazm side: propose the move. Writes a request row and nothing else.
  ///
  /// `ptc_insert_bazm` is the gate. There is deliberately no member write here
  /// — the Bazm In-Charge cannot put anyone into a circle.
  Future<void> propose({
    required String orgMemberId,
    required String fromPocketId,
    required String toCircleId,
  }) async {
    await supabase.from('pocket_to_circle_requests').insert({
      'org_member_id': orgMemberId,
      'from_pocket_id': fromPocketId,
      'to_circle_id': toCircleId,
      'initiated_by': currentUserId,
    });
    ref.invalidate(promotionRequestsProvider);
  }

  /// Circle side: accept, and the member becomes a circle member.
  ///
  /// An RPC rather than two updates, because it cannot be done from the client
  /// at all. Flipping the member and closing the request must land together,
  /// and `om_update_scoped` bars a Circle In-Charge from a row that is still
  /// `member_type='pocket'` — see `99a_build08_gaps.sql` §2.
  Future<void> accept(String requestId) =>
      _decide('accept_pocket_to_circle', requestId);

  /// Circle side: reject. The member stays where they are.
  Future<void> reject(String requestId) =>
      _decide('reject_pocket_to_circle', requestId);

  Future<void> _decide(String rpc, String requestId) async {
    await supabase.rpc(rpc, params: {'p_request_id': requestId});
    ref.invalidate(promotionRequestsProvider);
  }
}
