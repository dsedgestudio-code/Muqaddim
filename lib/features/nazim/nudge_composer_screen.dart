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
import '../../widgets/primary_button.dart';

/// Send a nudge — a short message pushed to a group, an entity or one person.
///
/// ── ⚠️ THE FEATURE EXISTED IN FULL AND NOTHING COULD REACH IT ─────────────
/// `nazim_nudges` has a table, eleven target scopes, a read policy resolving
/// every one, an update policy, a provider, a model and a banner widget that
/// `role_shell.dart` renders on every In-Charge's dashboard. What it did not
/// have was any caller of `NudgeActions.send()`. The Nazim could receive the
/// consequences of a nudge and never send one.
///
/// This screen is that caller. Patch 140 supplied the other missing half — the
/// trigger that turns a sent nudge into a notification on somebody's phone.
///
/// ⚠️ THE RECIPIENT COUNT IS NOT DECORATION. Several audiences currently
/// resolve to nobody — there is no Bazm In-Charge and no one in the finance or
/// library departments — and a nudge to an empty audience succeeds, stores,
/// triggers correctly and notifies zero people. Everything works and nothing
/// happens. The count makes that visible before sending rather than never.
class NudgeComposerScreen extends ConsumerStatefulWidget {
  const NudgeComposerScreen({super.key});

  @override
  ConsumerState<NudgeComposerScreen> createState() =>
      _NudgeComposerScreenState();
}

/// One audience the Nazim can aim at.
///
/// `value` matches `nazim_nudges_target_scope_check` exactly; an option this
/// list invented would be refused by the database on send.
typedef _Audience = ({String value, String label, String? picker});

class _NudgeComposerScreenState extends ConsumerState<NudgeComposerScreen> {
  final _message = TextEditingController();
  String _scope = 'all';
  String? _targetId;
  bool _busy = false;

  /// ⚠️ `bazm_incharges` AND NOT `bazm_incharge`. Both spellings are legal —
  /// the singular is the original and live rows may carry it — but only one
  /// should be offered, or the same audience appears twice under two names.
  /// The plural is the one that matches its siblings.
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
    final count = ref.watch(
      nudgeAudienceCountProvider(scope: _scope, targetId: _targetId),
    );

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Send a nudge',
        subtitle: 'A short message, pushed',
      ),
      body: ListView(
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
              // ⚠️ RESET. A pocket id left behind on a circle-scoped nudge
              // passes `nudge_entity_needs_target` — it only asks whether an
              // id is present — and aims the message at nothing, because the
              // read policy matches the id against the wrong column.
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
            label: 'Send',
            isLoading: _busy,
            onPressed: _busy ? null : _send,
          ),
        ],
      ),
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
