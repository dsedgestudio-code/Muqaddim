import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/task.dart';

/// One task row, with an inline completion checkbox.
class TaskCard extends StatelessWidget {
  final Task task;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onTap;

  const TaskCard({
    required this.task,
    this.onToggle,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    final due = task.dueDate;
    final dueLabel = due == null
        ? null
        : task.isOverdue
            ? 'Overdue — ${due.day}/${due.month}'
            : 'Due ${due.day}/${due.month}';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: spaceScreen,
        vertical: spaceMicro,
      ),
      child: Material(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: spaceSmall,
              vertical: spaceSmall,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: task.isOverdue && !task.isCompleted
                    ? colorRed
                    : theme.dividerColor,
              ),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: task.isCompleted,
                  onChanged: onToggle == null
                      ? null
                      : (v) => onToggle!(v ?? false),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        task.title,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: task.isCompleted ? context.textSecondary : onSurface,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (dueLabel != null || task.assignedToName != null) ...[
                        const SizedBox(height: spaceMicro),
                        Row(
                          children: [
                            if (dueLabel != null)
                              Text(
                                dueLabel,
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: task.isOverdue && !task.isCompleted
                                      ? colorRed
                                      : context.textSecondary,
                                ),
                              ),
                            if (dueLabel != null && task.assignedToName != null)
                              Text(' · ', style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                            if (task.assignedToName != null)
                              Flexible(
                                child: Text(
                                  task.assignedToName!,
                                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
