import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/member_transfer.dart';
import 'auth_provider.dart';
import 'circle_ic_provider.dart';
import 'members_provider.dart';
import 'nazim_provider.dart';
import 'pocket_ic_provider.dart';

part 'transfers_provider.g.dart';

/// Members being moved, that the caller is party to.
///
/// ⚠️ NOT CACHED. `cacheFor` is right for a list somebody browses; this one
/// decides whether an In-Charge sees that a person is waiting on his answer,
/// and a three-minute window there means three minutes of somebody else's
/// member sitting in limbo with nothing on screen.
@riverpod
Future<List<MemberTransfer>> pendingTransfers(PendingTransfersRef ref) async {
  final rows = await supabase.rpc('my_member_transfers');
  return ((rows as List?) ?? const [])
      .map((e) => MemberTransfer.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}

/// The four moves, and who may make them.
///
/// ── ⚠️ AUTHORISATION IS THE DATABASE'S, NOT THIS CLASS'S ──────────────────
/// Patch 189 decides all of it: the sending In-Charge may propose, the
/// receiving one may accept or decline, the Nazim may move anybody directly,
/// and a seated In-Charge cannot be moved at all. Every one of those raises a
/// sentence a person can read, and the screens show it rather than a generic
/// failure — so this class adds no checks of its own. Duplicating them here
/// would give two places to disagree.
@riverpod
class TransferActions extends _$TransferActions {
  @override
  void build() {}

  /// Propose sending somebody to another circle or pocket.
  ///
  /// The owner's design: the In-Charge who HOLDS the person starts it, never
  /// the member. Exactly one destination — the database refuses both or
  /// neither.
  Future<void> request(
    String profileId, {
    String? toCircleId,
    String? toPocketId,
  }) async {
    await supabase.rpc('request_member_transfer', params: {
      'p_profile': profileId,
      'p_to_circle': toCircleId,
      'p_to_pocket': toPocketId,
    });
    _refresh();
  }

  Future<void> accept(String transferId) async {
    await supabase
        .rpc('accept_member_transfer', params: {'p_id': transferId});
    _refresh();
  }

  Future<void> decline(String transferId) async {
    await supabase
        .rpc('decline_member_transfer', params: {'p_id': transferId});
    _refresh();
  }

  /// The Nazim's direct move — no request, nobody's approval.
  ///
  /// ⚠️ IT CLOSES ANY PENDING TRANSFER FOR THAT PERSON, in the function
  /// itself. Two answers to "where is this member" is worse than either.
  Future<void> moveDirect(
    String profileId, {
    String? toCircleId,
    String? toPocketId,
  }) async {
    await supabase.rpc('move_member', params: {
      'p_profile': profileId,
      'p_to_circle': toCircleId,
      'p_to_pocket': toPocketId,
    });
    _refresh();
  }

  /// ⚠️ EVERY ROSTER THE MOVE TOUCHES, ON BOTH SIDES. A transfer changes who
  /// is in TWO groups, and the screens showing them are not the screen the
  /// action was taken from. Invalidating only the list in front of you is how
  /// a member appears to be in two circles until something else happens to
  /// refresh.
  void _refresh() {
    ref.invalidate(pendingTransfersProvider);
    ref.invalidate(membersNotifierProvider);
    ref.invalidate(myCircleMembersProvider);
    ref.invalidate(myPocketMembersProvider);
    ref.invalidate(myPocketMemberListProvider);
    ref.invalidate(roofkaListProvider);
    ref.invalidate(currentProfileProvider);
  }
}
