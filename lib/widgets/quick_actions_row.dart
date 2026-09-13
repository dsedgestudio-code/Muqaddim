import 'package:flutter/material.dart';
import '../app/theme.dart';

/// One shortcut in a [QuickActionsRow].
class QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

/// Horizontal row of shortcuts under the hero card.
///
/// Only pass actions the current role can actually perform — an action that
/// fails on tap is worse than one that was never offered. RLS will refuse it
/// either way; this is about not promising it.
class QuickActionsRow extends StatelessWidget {
  final List<QuickAction> actions;

  const QuickActionsRow({required this.actions, super.key});

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Row(
        children: [
          for (final a in actions) ...[
            _ActionChip(action: a),
            if (a != actions.last) const SizedBox(width: spaceSmall),
          ],
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final QuickAction action;
  const _ActionChip({required this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardTheme.color ?? theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 92,
          padding: const EdgeInsets.symmetric(vertical: spaceMedium),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(action.icon, color: context.accent, size: 22),
              const SizedBox(height: spaceSmall),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceMicro),
                child: Text(
                  action.label,
                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
