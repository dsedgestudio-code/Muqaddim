import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/weekly_challenge_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Set the week's challenge. Nazim only.
///
/// ── ⚠️ THE TABLE EXISTED AND WAS UNREACHABLE FROM BOTH SIDES ──────────────
/// `weekly_challenges` was created with RLS enabled and both policies
/// commented out, which is deny-all — no client role could read or write it,
/// and nothing in `lib/` ever named it. Patch 142 opened it, dropped
/// `reward_points` (rule 21 keeps points private), and added the RPC that
/// scores progress from attendance already recorded.
///
/// ⚠️ THERE IS NO POINTS FIELD ON THIS FORM AND THERE MUST NOT BE. The column
/// is gone from the database precisely so that adding one back here would fail
/// rather than quietly become the first place in the app that shows a score.
class WeeklyChallengeScreen extends ConsumerStatefulWidget {
  const WeeklyChallengeScreen({super.key});

  @override
  ConsumerState<WeeklyChallengeScreen> createState() =>
      _WeeklyChallengeScreenState();
}

class _WeeklyChallengeScreenState extends ConsumerState<WeeklyChallengeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _target = TextEditingController(text: '2');

  late DateTime _start = _mondayOf(DateTime.now());
  late DateTime _end = _mondayOf(DateTime.now()).add(const Duration(days: 6));

  /// The challenge being edited, or null when composing a new one.
  String? _editing;
  bool _busy = false;

  /// The Monday of [d]'s week. `DateTime.weekday` is 1 for Monday.
  static DateTime _mondayOf(DateTime d) =>
      DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allWeeklyChallengesProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Weekly challenge',
        subtitle: 'One goal for the week',
      ),
      body: async.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState(
          message: 'Could not load the challenges.',
          onRetry: () => ref.invalidate(allWeeklyChallengesProvider),
        ),
        data: (all) => Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceScreen, spaceLarge, spaceScreen, 0),
                child: Text(
                  'Everyone sees this. Progress is counted from the '
                  'programmes people are already marked present at — there is '
                  'nothing extra for anyone to record.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textSecondary),
                ),
              ),
              const SizedBox(height: spaceMedium),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _title,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Title'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'A title is required' : null,
                    ),
                    TextFormField(
                      controller: _description,
                      maxLength: 300,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Why it matters (optional)',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: spaceSmall),
                    TextFormField(
                      controller: _target,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Gatherings to attend',
                        // The unit is in the label, not left to be inferred:
                        // a bare "target" is what made this column useless.
                        helperText: 'How many programmes, inside the week',
                      ),
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        if (n == null) return 'Enter a number';
                        // `wc_target_positive` refuses zero anyway; catching it
                        // here turns a constraint violation into a sentence.
                        if (n < 1) return 'Must be at least 1';
                        return null;
                      },
                    ),
                    const SizedBox(height: spaceMedium),
                    Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            label: 'From',
                            value: _start,
                            onPick: (d) => setState(() {
                              _start = d;
                              // Keep the week valid: `wc_week_ordered` refuses
                              // an end before its start, and silently shifting
                              // is kinder than a rejected save.
                              if (_end.isBefore(_start)) {
                                _end = _start.add(const Duration(days: 6));
                              }
                            }),
                          ),
                        ),
                        const SizedBox(width: spaceMedium),
                        Expanded(
                          child: _DateField(
                            label: 'To',
                            value: _end,
                            firstDate: _start,
                            onPick: (d) => setState(() => _end = d),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: spaceLarge),
                    PrimaryButton(
                      label: _editing == null ? 'Set the challenge' : 'Save changes',
                      isLoading: _busy,
                      onPressed: _busy ? null : _save,
                    ),
                    if (_editing != null) ...[
                      const SizedBox(height: spaceSmall),
                      TextButton(
                        onPressed: _busy ? null : _clearForm,
                        child: const Text('Cancel edit'),
                      ),
                    ],
                  ],
                ),
              ),

              if (all.isNotEmpty) ...[
                const SectionHeader(title: 'Set so far'),
                for (final c in all)
                  AppCard(
                    title: c['title'] as String? ?? '',
                    subtitle:
                        '${c['week_start']} to ${c['week_end']} · '
                        '${c['target']} gatherings',
                    onTap: () => _edit(c),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Remove',
                      onPressed: () => _remove(c['id'] as String),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _clearForm() => setState(() {
        _editing = null;
        _title.clear();
        _description.clear();
        _target.text = '2';
        _start = _mondayOf(DateTime.now());
        _end = _start.add(const Duration(days: 6));
      });

  void _edit(Map<String, dynamic> c) => setState(() {
        _editing = c['id'] as String;
        _title.text = c['title'] as String? ?? '';
        _description.text = c['description'] as String? ?? '';
        _target.text = '${c['target']}';
        _start = DateTime.parse(c['week_start'] as String);
        _end = DateTime.parse(c['week_end'] as String);
      });

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      await ref.read(weeklyChallengeActionsProvider.notifier).save(
            id: _editing,
            title: _title.text.trim(),
            description: _description.text.trim().isEmpty
                ? null
                : _description.text.trim(),
            target: int.parse(_target.text.trim()),
            weekStart: _start,
            weekEnd: _end,
          );
      if (!mounted) return;
      _clearForm();
      AppFeedback.showSuccess(context, message: 'Set. Everyone can see it.');
    } catch (e) {
      if (!mounted) return;
      // ⚠️ THE OVERLAP CASE IS NAMED, because it is the one a Nazim will
      // actually hit and "could not save" would leave them guessing. Two live
      // challenges are refused by `wc_no_overlap` rather than by this screen.
      final overlapping = e.toString().contains('wc_no_overlap');
      AppFeedback.showError(
        context,
        message: overlapping
            ? 'Those dates overlap a challenge you have already set.'
            : 'Could not save that challenge.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String id) async {
    try {
      await ref.read(weeklyChallengeActionsProvider.notifier).remove(id);
      if (!mounted) return;
      if (_editing == id) _clearForm();
      AppFeedback.showSuccess(context, message: 'Removed.');
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, message: 'Could not remove that.');
    }
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime value;
  final DateTime? firstDate;
  final ValueChanged<DateTime> onPick;

  const _DateField({
    required this.label,
    required this.value,
    required this.onPick,
    this.firstDate,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value,
          // A past week can still be set — a Nazim writing up last week's
          // challenge after the fact is legitimate, and progress is counted
          // from records that already exist either way.
          firstDate: firstDate ?? DateTime(now.year - 1),
          lastDate: DateTime(now.year + 2),
        );
        if (picked != null) onPick(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text('${value.day}/${value.month}/${value.year}'),
      ),
    );
  }
}
