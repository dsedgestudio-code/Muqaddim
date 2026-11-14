import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/bazms_provider.dart';
import '../../providers/circles_provider.dart';
import '../../providers/members_provider.dart';
import '../../providers/nudge_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// Send a nudge — a short message pushed to a group, an entity or one person,
/// and review past nudges and their replies.
class NudgeComposerScreen extends ConsumerStatefulWidget {
  const NudgeComposerScreen({super.key});

  @override
  ConsumerState<NudgeComposerScreen> createState() =>
      _NudgeComposerScreenState();
}

/// One audience the Nazim can aim at.
typedef _Audience = ({String value, String label, String? picker});

class _NudgeComposerScreenState extends ConsumerState<NudgeComposerScreen> {
  final _message = TextEditingController();
  String _scope = 'all';
  String? _targetId;
  bool _busy = false;

  static const List<_Audience> _audiences = [
    (value: 'all', label: 'Everyone', picker: null),
    (value: 'circle_incharges', label: 'All Circle In-Charges', picker: null),
    (value: 'bazm_incharges', label: 'All Bazm In-Charges', picker: null),
    (value: 'pocket_incharges', label: 'All Pocket In-Charges', picker: null),
    (value: 'finance', label: 'Finance', picker: null),
    (value: 'library', label: 'Library', picker: null),
    (value: 'circle', label: 'One circle', picker: 'circle'),
    (value: 'bazm', label: 'One Bazm', picker: 'bazm'),
    (value: 'pocket', label: 'One pocket', picker: 'pocket'),
    (value: 'specific', label: 'One person', picker: 'person'),
  ];

  _Audience get _audience =>
      _audiences.firstWhere((a) => a.value == _scope);

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: context.pageSurface,
        appBar: const AppHeader(
          title: 'Nudges',
          subtitle: 'Push messages & replies',
          bottom: TabBar(
            tabs: [
              Tab(text: 'Compose'),
              Tab(text: 'Sent & Replies'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildComposerTab(context),
            const _SentNudgesTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildComposerTab(BuildContext context) {
    final count = ref.watch(
      nudgeAudienceCountProvider(scope: _scope, targetId: _targetId),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceLarge, spaceScreen, spaceXL),
      children: [
        TextField(
          controller: _message,
          maxLines: 4,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'What do you want to say?',
            alignLabelWithHint: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: spaceMedium),

        DropdownButtonFormField<String>(
          initialValue: _scope,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Who gets it'),
          items: [
            for (final a in _audiences)
              DropdownMenuItem(
                value: a.value,
                child: Text(a.label,
                    overflow: TextOverflow.ellipsis, maxLines: 1),
              ),
          ],
          onChanged: (v) => setState(() {
            _scope = v ?? 'all';
            _targetId = null;
          }),
        ),

        if (_audience.picker != null) ...[
          const SizedBox(height: spaceMedium),
          _TargetPicker(
            kind: _audience.picker!,
            value: _targetId,
            onChanged: (v) => setState(() => _targetId = v),
          ),
        ],

        const SizedBox(height: spaceSmall),
        _ReachLine(count: count.valueOrNull, loading: count.isLoading),

        const SizedBox(height: spaceLarge),
        PrimaryButton(
          label: 'Send Nudge',
          isLoading: _busy,
          onPressed: _busy ? null : _send,
        ),
      ],
    );
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty) {
      AppFeedback.showError(context, message: 'Write the message first.');
      return;
    }
    if (nudgeScopeNeedsTarget(_scope) && _targetId == null) {
      AppFeedback.showError(context,
          message: 'Choose which one this is for.');
      return;
    }

    // ⚠️ AN EMPTY AUDIENCE IS CONFIRMED, NOT REFUSED. It is a legitimate
    // thing to do — appointing the Bazm In-Charge tomorrow does not make
    // today's nudge wrong — but it must not happen by accident, because
    // everything about the send looks successful.
    final reach = ref
        .read(nudgeAudienceCountProvider(scope: _scope, targetId: _targetId))
        .valueOrNull;
    if (reach == 0 && !await _confirmEmpty()) return;

    setState(() => _busy = true);
    try {
      await ref.read(nudgeActionsProvider.notifier).send(
            message: text,
            scope: _scope,
            targetId: _targetId,
          );
      if (!mounted) return;
      _message.clear();
      AppFeedback.showSuccess(
        context,
        message: reach == null ? 'Sent.' : 'Sent to $reach ${_people(reach)}.',
      );
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, message: 'Could not send that nudge.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmEmpty() async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('This reaches nobody'),
          content: Text(
            'No one currently matches "${_audience.label}", so this nudge '
            'will not notify anyone. Send it anyway?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Send anyway'),
            ),
          ],
        ),
      ) ??
      false;
}

String _people(int n) => n == 1 ? 'person' : 'people';

/// The live "this reaches N people" line under the audience picker.
class _ReachLine extends StatelessWidget {
  final int? count;
  final bool loading;

  const _ReachLine({required this.count, required this.loading});

  @override
  Widget build(BuildContext context) {
    final (text, alert) = switch ((loading, count)) {
      (true, _) => ('Counting…', false),
      (_, null) => ('Choose who this is for.', false),
      (_, 0) => ('This reaches nobody right now.', true),
      (_, final n) => ('Reaches $n ${_people(n!)}.', false),
    };

    return Row(
      children: [
        Icon(
          alert ? Icons.error_outline : Icons.people_outline,
          size: 16,
          color: alert ? colorRed : context.textSecondary,
        ),
        const SizedBox(width: spaceSmall),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: alert ? colorRed : context.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Which circle, Bazm, pocket or person — whichever the scope calls for.
class _TargetPicker extends ConsumerWidget {
  final String kind;
  final String? value;
  final ValueChanged<String?> onChanged;

  const _TargetPicker({
    required this.kind,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (label, options) = switch (kind) {
      'circle' => (
          'Which circle',
          ref
              .watch(circlesNotifierProvider)
              .valueOrNull
              ?.map((c) => (id: c.id, name: c.name))
              .toList(),
        ),
      'bazm' => (
          'Which Bazm',
          ref
              .watch(bazmsNotifierProvider)
              .valueOrNull
              ?.map((b) => (id: b.id, name: b.name))
              .toList(),
        ),
      'pocket' => (
          'Which pocket',
          ref
              .watch(pocketsNotifierProvider)
              .valueOrNull
              ?.map((p) => (id: p.id, name: p.name))
              .toList(),
        ),
      // ⚠️ ONLY PEOPLE WITH AN ACCOUNT. `target_id` is matched against
      // `auth.uid()`, and a pocket member added by hand has no profile at all
      // — offering them would send a nudge nobody can ever receive.
      _ => (
          'Which person',
          ref
              .watch(membersNotifierProvider)
              .valueOrNull
              ?.where((m) => m.profileId != null)
              .map((m) => (id: m.profileId!, name: m.fullName))
              .toList(),
        ),
    };

    if (options == null) return const LinearProgressIndicator(minHeight: 2);
    if (options.isEmpty) {
      return Text(
        'There are none to choose from yet.',
        style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
      );
    }

    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final o in options)
          DropdownMenuItem(
            value: o.id,
            child:
                Text(o.name, overflow: TextOverflow.ellipsis, maxLines: 1),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _SentNudgesTab extends ConsumerWidget {
  const _SentNudgesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sentAsync = ref.watch(sentNudgesWithRepliesProvider);

    return sentAsync.when(
      loading: () => const ShimmerList(),
      error: (e, _) => ErrorState.fromError(
        e,
        () => ref.invalidate(sentNudgesWithRepliesProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyState(
            illustration: EmptyStateArt.tasks,
            title: 'No sent nudges yet',
            subtitle: 'Nudges you broadcast and member replies will appear here.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceStandard, spaceScreen, 96),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: spaceMedium),
          itemBuilder: (_, i) => _SentNudgeCard(item: items[i]),
        );
      },
    );
  }
}

class _SentNudgeCard extends StatefulWidget {
  final SentNudgeItem item;
  const _SentNudgeCard({required this.item});

  @override
  State<_SentNudgeCard> createState() => _SentNudgeCardState();
}

class _SentNudgeCardState extends State<_SentNudgeCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final n = widget.item;

    return Container(
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
      ),
      padding: const EdgeInsets.all(spaceStandard),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _scopeLabel(n.targetScope),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: context.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                _timeAgo(n.createdAt),
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textMuted),
              ),
            ],
          ),
          const SizedBox(height: spaceSmall),
          Text(
            n.message,
            style: AppTextStyles.bodyLarge
                .copyWith(color: context.textPrimary, height: 1.35),
          ),
          const SizedBox(height: spaceMedium),

          Row(
            children: [
              Icon(Icons.visibility_outlined,
                  size: 15, color: context.textSecondary),
              const SizedBox(width: 4),
              Text(
                '${n.readBy.length} read',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
              const SizedBox(width: spaceMedium),
              Icon(Icons.reply_outlined,
                  size: 15, color: context.textSecondary),
              const SizedBox(width: 4),
              Text(
                '${n.replies.length} ${n.replies.length == 1 ? 'reply' : 'replies'}',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
              if (n.replies.isNotEmpty) ...[
                const Spacer(),
                InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      children: [
                        Text(
                          _expanded ? 'Hide replies' : 'Show replies',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: context.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 16,
                          color: context.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),

          if (n.replies.isNotEmpty && _expanded) ...[
            const SizedBox(height: spaceSmall),
            const Divider(height: 1),
            const SizedBox(height: spaceSmall),
            for (final r in n.replies)
              Padding(
                padding: const EdgeInsets.only(top: spaceSmall),
                child: Container(
                  padding: const EdgeInsets.all(spaceSmall),
                  decoration: BoxDecoration(
                    color: context.pageSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: context.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person_outline,
                              size: 14, color: context.accent),
                          const SizedBox(width: 4),
                          Text(
                            r.senderName,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: context.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _timeAgo(r.createdAt),
                            style: AppTextStyles.labelSmall
                                .copyWith(color: context.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.message,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _scopeLabel(String scope) => switch (scope) {
        'all' => 'Everyone',
        'circle_incharges' => 'Circle In-Charges',
        'bazm_incharges' || 'bazm_incharge' => 'Bazm In-Charges',
        'pocket_incharges' => 'Pocket In-Charges',
        'finance' => 'Finance',
        'library' => 'Library',
        'circle' => 'Circle',
        'bazm' => 'Bazm',
        'pocket' => 'Pocket',
        'specific' => 'Direct',
        _ => scope,
      };

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

