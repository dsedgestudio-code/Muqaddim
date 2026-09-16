import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'primary_button.dart';

/// Ask for a new name for something that already has one.
///
/// Returns the trimmed new name, or **null** when the user cancelled, cleared
/// the field, or typed back what was already there. Callers can therefore fire
/// the write unconditionally on a non-null result — no rename is ever sent for
/// a name that did not change, and a blank one never reaches a NOT NULL column.
///
/// Shared by circles and pockets, which is why it takes a label rather than
/// assuming either.
Future<String?> showRenameSheet({
  required BuildContext context,
  required String title,
  required String label,
  required String initial,
}) async {
  final typed = await showModalBottomSheet<String>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _RenameSheet(title: title, label: label, initial: initial),
  );

  // Normalising here rather than inside the sheet keeps the "null means do not
  // write" rule in one place, where every caller can see it.
  final next = typed?.trim() ?? '';
  if (next.isEmpty || next == initial.trim()) return null;
  return next;
}

/// ⚠️ The controller belongs to a StatefulWidget, NOT to the calling function.
///
/// `showModalBottomSheet`'s future resolves the moment the pop STARTS, while
/// the sheet is still animating out and its `TextField` is still rebuilding.
/// Creating the controller beside the `await` and disposing it once the future
/// returned threw "A TextEditingController was used after being disposed" on
/// every save. Owning it here ties disposal to the widget's own lifecycle,
/// which outlives the animation.
class _RenameSheet extends StatefulWidget {
  final String title;
  final String label;
  final String initial;

  const _RenameSheet({
    required this.title,
    required this.label,
    required this.initial,
  });

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        // Keeps the field above the keyboard.
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: AppTextStyles.headlineLarge),
          const SizedBox(height: spaceLarge),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: widget.label),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: spaceLarge),
          PrimaryButton(label: 'Save', onPressed: _submit),
        ],
      ),
    );
  }
}
