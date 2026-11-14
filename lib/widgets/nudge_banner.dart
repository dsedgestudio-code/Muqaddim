import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../providers/nudge_provider.dart';
import 'primary_button.dart';

/// Shows Nazim's message with Reply and Dismiss buttons.
class NudgeBanner extends ConsumerWidget {
  final NudgeEntry nudge;

  const NudgeBanner({
    required this.nudge,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Material(
        color: context.deep,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(spaceStandard),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.accent.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.notifications_active, color: context.accent, size: 22),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'From the Nazim',
                      style: AppTextStyles.labelLarge.copyWith(color: context.onHeader),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: spaceMicro),
                    Text(
                      nudge.message,
                      style: AppTextStyles.bodyMedium.copyWith(color: context.onHeaderSoft),
                    ),
                    const SizedBox(height: spaceSmall),
                    InkWell(
                      onTap: () => showNudgeReplySheet(
                        context,
                        ref: ref,
                        nudgeId: nudge.id,
                        nudgeMessage: nudge.message,
                      ),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: spaceMicro, vertical: spaceMicro),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.reply_rounded,
                                size: 16, color: context.accent),
                            const SizedBox(width: 4),
                            Text(
                              'Reply',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: context.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                color: context.onHeaderSoft,
                tooltip: 'Dismiss',
                onPressed: () {
                  ref.read(nudgeActionsProvider.notifier).markRead(nudge.id);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the custom message reply sheet for a nudge.
Future<void> showNudgeReplySheet(
  BuildContext context, {
  required WidgetRef ref,
  required String nudgeId,
  required String nudgeMessage,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _NudgeReplySheet(
      ref: ref,
      nudgeId: nudgeId,
      nudgeMessage: nudgeMessage,
    ),
  );
}

class _NudgeReplySheet extends StatefulWidget {
  final WidgetRef ref;
  final String nudgeId;
  final String nudgeMessage;

  const _NudgeReplySheet({
    required this.ref,
    required this.nudgeId,
    required this.nudgeMessage,
  });

  @override
  State<_NudgeReplySheet> createState() => _NudgeReplySheetState();
}

class _NudgeReplySheetState extends State<_NudgeReplySheet> {
  final _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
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
          const Text('Reply to the Nazim', style: AppTextStyles.headlineLarge),
          const SizedBox(height: spaceSmall),

          // Quoted original nudge
          Container(
            padding: const EdgeInsets.all(spaceSmall),
            decoration: BoxDecoration(
              color: context.cardSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border(
                left: BorderSide(color: context.accent, width: 3),
              ),
            ),
            child: Text(
              widget.nudgeMessage,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ),
          const SizedBox(height: spaceMedium),

          TextField(
            controller: _message,
            autofocus: true,
            maxLines: 3,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Your reply',
              alignLabelWithHint: true,
              hintText: 'Type your message to the Nazim...',
            ),
          ),
          const SizedBox(height: spaceLarge),

          PrimaryButton(
            label: 'Send Reply',
            icon: Icons.send_rounded,
            isLoading: _busy,
            onPressed: _send,
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty) {
      AppFeedback.showError(context, message: 'Please write a message first.');
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.ref.read(nudgeActionsProvider.notifier).reply(
            nudgeId: widget.nudgeId,
            message: text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      AppFeedback.showSuccess(context, message: 'Reply sent to the Nazim.');
    } catch (_) {
      if (!mounted) return;
      AppFeedback.showError(context, message: 'Could not send reply.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

