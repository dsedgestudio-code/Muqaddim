import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

part 'organization_repository.g.dart';

/// Data-layer access for circles, pockets, org members, and Nazim operations.
///
/// Covers the organisational structure: circles, pockets, member management,
/// role assignment, and the Nazim's admin operations. Everything about "who
/// belongs where and holds what role" passes through here.
class OrganizationRepository {
  final SupabaseClient _client;

  const OrganizationRepository(this._client);

  // ── Circles ──────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchCircles() async {
    final data = await _client.from('circles').select('*').order('name');
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<void> renameCircle(String id, String name) =>
      _client.from('circles').update({'name': name}).eq('id', id);

  // ── Pockets ──────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchPockets() async {
    final data = await _client
        .from('pockets_view')
        .select('*')
        .order('circle_name')
        .order('name');
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<void> renamePocket(String id, String name) =>
      _client.from('pockets').update({'name': name}).eq('id', id);

  // ── Profiles (Nazim scope) ───────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchAllProfiles() async {
    final data =
        await _client.from('profiles').select('*').order('full_name');
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> fetchRoofkaProfiles() async {
    final data = await _client
        .from('profiles')
        .select('*')
        .eq('role', 'roofka')
        .order('full_name');
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> fetchCircleProfiles(String circleId) async {
    final data = await _client
        .from('profiles')
        .select('*')
        .eq('circle_id', circleId)
        .neq('role', 'nazim')
        .order('full_name');
    return (data as List).cast<Map<String, dynamic>>();
  }

  /// Correct someone's name or phone. Nothing else is writable.
  Future<void> updateProfileDetails(
      String profileId, Map<String, dynamic> patch) =>
      _client.from('profiles').update(patch).eq('id', profileId);

  /// Promote/demote via the `set_member_rank` RPC.
  Future<void> setMemberRank(String profileId, String rank) =>
      _client.rpc('set_member_rank', params: {
        'p_profile_id': profileId,
        'p_rank': rank,
      });

  /// Deactivate or restore an account via RPC.
  Future<void> setProfileActive(String profileId, bool isActive) =>
      _client.rpc('set_profile_active', params: {
        'p_profile_id': profileId,
        'p_active': isActive,
      });

  /// Assign a role via the `assign_role` RPC.
  /// ⚠️ FIVE ARGUMENTS SINCE PATCH 131, AND THE FOUR-ARGUMENT VERSION WAS
  /// DROPPED RATHER THAN LEFT BESIDE IT. Postgres would have kept both as
  /// overloads, and a caller still passing four would silently have got the old
  /// behaviour — which demoted EVERY Bazm In-Charge in the organisation
  /// whenever one was appointed. That was correct while the schema allowed only
  /// one; patch 130 made several Bazms possible and turned it into a coup.
  /// Dropping the old signature is what forces this call site to be updated
  /// rather than quietly rotting.
  ///
  /// [bazmId] is REQUIRED by the database when [newRole] is `bazm_incharge`.
  /// Without it the appointment succeeds and the person then sees nothing,
  /// because every Bazm-scoped policy keys on `bazm_id = my_bazm_id()`.
  Future<void> assignRole({
    required String profileId,
    required String newRole,
    String? circleId,
    String? pocketId,
    String? bazmId,
  }) =>
      _client.rpc('assign_role', params: {
        'p_profile_id': profileId,
        'p_new_role': newRole,
        'p_circle_id': circleId,
        'p_pocket_id': pocketId,
        'p_bazm_id': bazmId,
      });

  // ── Bazm / Expenses ──────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchPendingPocketExpenses() async {
    final data = await _client
        .from('expenses')
        // FK hint required — two profile FKs on `expenses`. See
        // expense_admin_provider for why a bare embed fails outright.
        .select('*, profiles!expenses_logged_by_fkey(full_name)')
        .eq('expense_source', 'pocket')
        .eq('submitted_to_finance', false)
        .order('expense_date', ascending: false);
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<void> approveExpense(String expenseId) =>
      _client.from('expenses').update({
        'submitted_to_finance': true,
        'submitted_at': DateTime.now().toIso8601String(),
      }).eq('id', expenseId);

  Future<void> reassignMemberToPocket(String memberId, String toPocketId) =>
      _client
          .from('org_members')
          .update({'pocket_id': toPocketId}).eq('id', memberId);

  /// Bazm summary — now via RPC instead of client-side folding.
  Future<Map<String, dynamic>> fetchBazmSummary() async {
    final result = await _client.rpc('bazm_dashboard_summary');
    return result as Map<String, dynamic>;
  }
}

@Riverpod(keepAlive: true)
OrganizationRepository organizationRepository(Ref ref) =>
    OrganizationRepository(ref.watch(supabaseClientProvider));
