import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/year_in_review.dart';

part 'year_in_review_provider.g.dart';

/// The signed-in member's own year.
///
/// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
/// reads `auth.uid()` and takes only a year, so there is nothing to pass and
/// no way to ask for somebody else's. See patch 149 — the privacy is in the
/// signature rather than in a policy this provider has to remember.
///
/// Null when the caller has no profile row, which is the shape a signed-out or
/// half-registered session takes.
@riverpod
Future<YearInReview?> myYearInReview(Ref ref, int year) async {
  final rows = await supabase.rpc(
    'my_year_in_review',
    params: {'p_year': year},
  ) as List;
  if (rows.isEmpty) return null;
  return YearInReview.fromJson(rows.first as Map<String, dynamic>);
}
