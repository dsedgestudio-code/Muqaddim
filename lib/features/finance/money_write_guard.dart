import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../providers/collection_provider.dart' show isClosedMonthError;

/// The one way a money write reports itself — SUGGESTIONS 3D-1, narrowed.
///
/// ── WHAT THIS REPLACES ────────────────────────────────────────────────────
///
/// A private `_guarded` existed **five times**: `aanat_tab`, `fund_tab`,
/// `zakat_screen`, `markaz_screen` and `finance_expenses_screen`. Four were
/// byte-identical; the fifth differed only by an optional success message.
///
/// That is the duplication worth removing, and it is worth removing because of
/// WHERE it is rather than how much of it there is. It owns three things that
/// must not drift across the money screens:
///
///   * the re-entrancy guard, which is what stops a second tap logging a
///     second donation while the first is still in flight;
///   * the sentence a closed month produces, which is the most common failure
///     on these screens and the only one the user can act on;
///   * resetting `busy` in `finally`, so a write that fails does not leave the
///     screen disabled until it is rebuilt.
///
/// ⚠️ AND IT IS NOT `CollectionTab<T>`. The plan in `SUGGESTIONS.md` proposed
/// collapsing the four collection tabs into one generic widget taking
/// `List<T>` with a `label` and an `amount`. That shape fits `fund_tab` and
/// nothing else: `aanat_tab` is a roster grouped by circle whose whole purpose
/// is showing the people with NO entry, `zaati_aanat_tab` is a year × month
/// grid keyed by both, and `special_causes_tab` is a two-level accordion of
/// causes each holding its own entries. Forcing three of the four into a list
/// of labelled amounts would have cost more than the duplication did. What
/// they genuinely share is this guard, so this is what got shared.
/// What a failed money write says, wherever it fails.
///
/// Split out from the mixin because `finance_expenses_screen` deliberately has
/// NO re-entrancy gate: its delete runs from a `Dismissible`, which has already
/// animated the row away by the time the write starts. A guard that silently
/// early-returned there would leave the list showing one thing and the database
/// holding another — so that screen keeps its own control flow and shares only
/// the sentence.
void showMoneyWriteError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(isClosedMonthError(error)
        // The most common failure on these screens, and the only one the
        // person looking at it can do anything about.
        ? 'That month is closed. Ask the Nazim to reopen it.'
        : 'Could not save that entry.'),
    backgroundColor: colorRed,
  ));
}

mixin MoneyWriteGuard<T extends StatefulWidget> on State<T> {
  bool _busy = false;

  /// True while a write is in flight. Screens disable their own controls with
  /// this — a row that stays tappable mid-write is how the same donation gets
  /// logged twice.
  bool get isBusy => _busy;

  /// Run [action] as the only write in flight, and say something useful if it
  /// fails.
  ///
  /// [success] is optional because most of these screens already show the
  /// result — a new row appears — and a snackbar on top of that is noise. It
  /// is passed where the change is NOT visible on screen, such as logging six
  /// months for one person at once.
  Future<void> guardedWrite(
    Future<void> Function() action, {
    String? success,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted || success == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    } catch (e) {
      if (!mounted) return;
      showMoneyWriteError(context, e);
    } finally {
      // Runs on the early `return` above too, so a successful silent write
      // does not leave the screen disabled forever.
      if (mounted) setState(() => _busy = false);
    }
  }
}
