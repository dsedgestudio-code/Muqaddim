import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/pocket.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/rename_sheet.dart';

/// Rename a pocket.
///
/// Lives here rather than on either screen because TWO roles hold this right:
/// `pockets_update_bazm_nazim` permits the Nazim and the Bazm In-Charge alike,
/// which follows from rule 18 — the Bazm In-Charge manages every pocket there
/// is. So the Nazim's drill-down and the Bazm In-Charge's detail screen call
/// the same function, and neither feature imports the other.
///
/// Note the asymmetry with circles: renaming one of those is Nazim-only
/// (`circles_update_nazim`), so it stays on the circle screen.
///
/// A patch map, not a whole row: sending only `name` leaves `description` and
/// `circle_id` untouched. Moving a pocket between circles is a different
/// operation and is deliberately not offered here.
Future<void> renamePocket(
  BuildContext context,
  WidgetRef ref,
  Pocket pocket,
) async {
  final name = await showRenameSheet(
    context: context,
    title: 'Rename pocket',
    label: 'Pocket name',
    initial: pocket.name,
  );
  if (name == null) return;

  try {
    await ref
        .read(pocketsNotifierProvider.notifier)
        .updatePocket(pocket.id, {'name': name});
  } catch (e) {
    if (!context.mounted) return;
    // RLS refuses anyone who is neither Nazim nor the Bazm In-Charge. Worth
    // naming, since the button is only rendered for those two — seeing this
    // means the role changed under the open screen.
    final denied = e.toString().contains('row-level security');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(denied
          ? 'You no longer have permission to rename this pocket.'
          : 'Could not rename the pocket.'),
      backgroundColor: colorRed,
    ));
  }
}
