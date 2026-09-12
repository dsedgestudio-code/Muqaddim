import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/office_overview.dart';

part 'office_overview_provider.g.dart';

/// The office the signed-in person holds, for the orientation shown once when
/// they are given it.
///
/// ⚠️ NO ARGUMENT, AND THAT IS THE PRIVACY. `my_office_overview()` reads
/// `auth.uid()` and takes nothing, so there is no id to pass and no way to ask
/// for another person's office. Same shape as `my_year_in_review()` — see
/// patch 177, which also explains why the RPC is `SECURITY INVOKER`: it can
/// show nothing its caller could not already read, so it can never widen the
/// halqa seal.
///
/// Null when the caller holds no office at all — a plain member, a guest, or a
/// half-registered session. That is a legitimate answer, not an error, and the
/// gate treats it as "nothing to show".
@riverpod
Future<OfficeOverview?> myOfficeOverview(Ref ref) async {
  final row = await supabase.rpc('my_office_overview');
  if (row == null) return null;
  return OfficeOverview.fromJson(Map<String, dynamic>.from(row as Map));
}
