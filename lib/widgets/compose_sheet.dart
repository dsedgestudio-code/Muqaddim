import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'primary_button.dart';

/// Ask for a block of free text — a wall post, a note.
///
/// Returns the trimmed text, or **null** when the user cancelled or wrote
/// nothing, so callers can post unconditionally on a non-null result.
///
/// Shared by the circle and pocket walls. Same reason [showRenameSheet] exists:
/// the controller has to be owned by a widget, not by the calling function.
/// `showModalBottomSheet`'s future resolves when the pop STARTS, while the
/// sheet is still animating out and its `TextField` still rebuilding — so
/// disposing beside the `await` throws, and not disposing at all leaks a
/// `ChangeNotifier` per post.
Future<String?> showComposeSheet({
  required BuildContext context,
  required String title,
  required String hint,
  int maxLength = 1000,
}) async {
  final text = await showModalBottomSheet<String>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) =>
        _ComposeSheet(title: title, hint: hint, maxLength: maxLength),
  );

  final next = text?.trim() ?? '';
  return next.isEmpty ? null : next;
}

class _ComposeSheet extends StatefulWidget {
  final String title;
  final String hint;
  final int maxLength;

  const _ComposeSheet({
    required this.title,
    required this.hint,
    required this.maxLength,
  });

  @override
  State<_ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<_ComposeSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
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
            maxLines: 5,
            maxLength: widget.maxLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: widget.hint),
          ),
          const SizedBox(height: spaceSmall),
          PrimaryButton(
            label: 'Post',
            onPressed: () => Navigator.of(context).pop(_controller.text),
          ),
        ],
      ),
    );
  }
}
