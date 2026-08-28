import 'package:flutter/material.dart';
import '../app/theme.dart';

/// CSV export action for an app bar.
///
/// CLAUDE.md rule 4: every list screen has one.
class CsvExportButton extends StatelessWidget {
  final VoidCallback onExport;
  final bool isLoading;

  /// Disabled when there is nothing to export — a CSV with only headers is a
  /// worse outcome than a greyed-out button.
  final bool hasData;

  const CsvExportButton({
    required this.onExport,
    this.isLoading = false,
    this.hasData = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = hasData && !isLoading;
    return IconButton(
      icon: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorPrimary,
              ),
            )
          : const Icon(Icons.download_outlined),
      tooltip: hasData ? 'Export CSV' : 'Nothing to export',
      onPressed: enabled ? onExport : null,
    );
  }
}
