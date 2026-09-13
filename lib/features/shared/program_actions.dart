import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Edit and delete, sitting just under the programme they belong to.
///
/// ── ⚠️ WHY THEY ARE NOT ON THE ROW ITSELF ─────────────────────────────────
/// Tapping a programme opens its attendance, and that is the thing In-Charges
/// do every week. Two small targets inside that tap area would turn the common
/// action into a game of accuracy, and the uncommon one into an accident.
///
/// A second line underneath — the owner's instruction, 2026-09-12 — keeps the
/// row's whole width tappable and survives 320dp at 1.6 text scale, where
/// anything placed beside a wrapping programme name does not.
///
/// ⚠️ SHARED BY THE CIRCLE AND POCKET SCREENS. They had the same programme list
/// duplicated already; adding a second copy of this would mean the next change
/// to either lands on one screen and not the other.
class ProgramActions extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const ProgramActions({
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Padding(
        // Matches `AppCard`'s own horizontal inset and sits inside the 5px its
        // vertical padding leaves, so the card and this row read as one block
        // rather than as a card with something loose after it.
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, 0, spaceScreen, spaceSmall),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded, size: 20),
              tooltip: 'Edit programme',
              visualDensity: VisualDensity.compact,
              color: context.textSecondary,
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: 'Delete programme',
              visualDensity: VisualDensity.compact,
              // ⚠️ RED, BECAUSE IT TAKES THE ATTENDANCE WITH IT. Colour is
              // never the only carrier — the tooltip says "Delete" and the
              // confirmation names how many marks go — but a destructive
              // control that looks identical to the benign one beside it is a
              // trap rather than a design.
              color: colorRed,
            ),
          ],
        ),
      );
}

/// The sentence to show when a programme write is refused.
///
/// ⚠️ RLS FIRST, BECAUSE IT IS THE LIKELY ONE AND THE LEAST LEGIBLE. A Circle
/// In-Charge who has been moved to another circle still has the old list on
/// screen; his edit fails with a row-level-security error that means nothing to
/// him. Everything else falls back to the server's own message, which is
/// written to be acted on, and only then to a generic line.
String programError(Object e, String fallback) {
  final s = e.toString();
  if (s.contains('row-level security')) {
    return 'You no longer have permission to change this programme.';
  }
  final m = RegExp(r'message: ([^,}]+)').firstMatch(s);
  final text = (m?.group(1) ?? '').trim();
  return text.isEmpty ? fallback : text;
}
