import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show showAdaptiveDialog;

/// Ask before doing something that cannot be taken back.
///
/// ── ⚠️ WHY THIS EXISTS, IN THE OWNER'S OWN WORDS ──────────────────────────
/// "The Nazim was trying to set my rank as a Rufqa, but he was messing around
/// and by mistake he set my rank as that." And: "confirmation messages are
/// like low effort and necessary — so you can add them anywhere it requires a
/// decision, in the Nazim, Circle In-Charge, or whatever place is necessary."
///
/// Every screen had been writing its own dialog, so some actions asked, some
/// did not, and the ones that did all asked slightly differently. One function
/// makes "did this ask?" a thing you can check rather than a thing you have to
/// read five files to find out.
///
/// ── ⚠️ CUPERTINO, ON THE OWNER'S INSTRUCTION ──────────────────────────────
/// He asked for the iPhone style, and it is the right shape for this job
/// independently: a `CupertinoAlertDialog` puts the two choices side by side
/// with the destructive one in red, so the weight of the decision is visible
/// before the finger moves. `showAdaptiveDialog` is what presents it, so an
/// Android build still gets platform-correct dismissal behaviour.
///
/// ⚠️ THE SAFE ANSWER IS THE DEFAULT ONE. PRODUCT.md: confirmation focus lands
/// on the safe action. `isDefaultAction` goes on Cancel, never on the verb —
/// a dialog whose emphasised button destroys something is a trap with a
/// question mark on it.
///
/// [danger] makes the verb red and is for anything that deletes, demotes,
/// refuses or removes. Leave it false for a decision that is merely
/// significant — accepting somebody, closing a month — where red would be
/// alarm rather than information.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String verb,
  bool danger = false,
  String cancel = 'Cancel',
}) async {
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(body),
      ),
      actions: [
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: danger,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(verb),
        ),
      ],
    ),
  );
  // ⚠️ NULL IS NO. A dialog dismissed by tapping outside it, or by the back
  // gesture, has not been agreed to — and `== true` is what makes that the
  // reading rather than a null slipping through as consent.
  return ok == true;
}
