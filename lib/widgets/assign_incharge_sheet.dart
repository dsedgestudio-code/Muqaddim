import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../models/profile.dart';
import '../providers/circles_provider.dart';
import '../providers/nazim_provider.dart';
import '../providers/pockets_provider.dart';
import '../widgets/confirm.dart';
import '../widgets/error_state.dart';
import '../widgets/icon_medallion.dart';
import '../widgets/shimmer_list.dart';

enum AssignableScope {
  circle('circle_incharge', 'Circle In-Charge'),
  pocket('pocket_incharge', 'Pocket In-Charge'),
  bazm('bazm_incharge', 'Bazm In-Charge'),
  finance('finance', 'Finance Rufqa'),
  library('library', 'Library Rufqa');

  final String roleKey;
  final String label;
  const AssignableScope(this.roleKey, this.label);
}

/// Opens the in-place In-Charge assignment sheet.
/// Returns true if an assignment was made.
Future<bool?> showAssignInchargeSheet(
  BuildContext context, {
  required AssignableScope scope,
  String? circleId,
  String? pocketId,
  String? bazmId,
  required String scopeName,
  Profile? currentHolder,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AssignInchargeSheet(
      scope: scope,
      circleId: circleId,
      pocketId: pocketId,
      bazmId: bazmId,
      scopeName: scopeName,
      currentHolder: currentHolder,
    ),
  );
}

class _AssignInchargeSheet extends ConsumerStatefulWidget {
  final AssignableScope scope;
  final String? circleId;
  final String? pocketId;
  final String? bazmId;
  final String scopeName;
  final Profile? currentHolder;

  const _AssignInchargeSheet({
    required this.scope,
    this.circleId,
    this.pocketId,
    this.bazmId,
    required this.scopeName,
    this.currentHolder,
  });

  @override
  ConsumerState<_AssignInchargeSheet> createState() =>
      _AssignInchargeSheetState();
}

class _AssignInchargeSheetState extends ConsumerState<_AssignInchargeSheet> {
  String _search = '';
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final profilesAsync = ref.watch(allProfilesProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: context.pageSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Grab handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: spaceScreen, vertical: spaceSmall),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assign ${widget.scope.label}',
                            style: AppTextStyles.headlineMedium.copyWith(
                              color: context.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.scopeName,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: context.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
              ),

              // Current Holder Card (if any)
              if (widget.currentHolder != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: spaceScreen, vertical: spaceMicro),
                  child: Container(
                    padding: const EdgeInsets.all(spaceStandard),
                    decoration: BoxDecoration(
                      color: context.cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.accentSoft),
                    ),
                    child: Row(
                      children: [
                        IconMedallion.initial(
                          widget.currentHolder!.fullName,
                          size: MedallionSize.small,
                        ),
                        const SizedBox(width: spaceMedium),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Current: ${widget.currentHolder!.fullName}',
                                style: AppTextStyles.bodyLarge.copyWith(
                                  color: context.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (widget.currentHolder!.phone != null)
                                Text(
                                  widget.currentHolder!.phone!,
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: context.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _relieve(widget.currentHolder!),
                          style: TextButton.styleFrom(
                            foregroundColor: colorRed,
                          ),
                          child: const Text('Relieve'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: spaceSmall),
              ],

              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: spaceScreen, vertical: spaceSmall),
                child: TextField(
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search members by name or phone',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: context.cardSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: context.hairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: context.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: context.accent),
                    ),
                  ),
                ),
              ),

              const Divider(height: 1),

              // Candidates List
              Expanded(
                child: profilesAsync.when(
                  loading: () => const ShimmerList(),
                  error: (e, _) => ErrorState.fromError(
                    e,
                    () => ref.invalidate(allProfilesProvider),
                  ),
                  data: (profiles) {
                    final candidates = profiles.where((p) {
                      if (!p.isActive) return false;
                      if (p.id == widget.currentHolder?.id) return false;
                      if (_search.isEmpty) return true;
                      final nameMatch =
                          p.fullName.toLowerCase().contains(_search);
                      final phoneMatch =
                          p.phone?.toLowerCase().contains(_search) ?? false;
                      return nameMatch || phoneMatch;
                    }).toList();

                    if (candidates.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(spaceLarge),
                          child: Text(
                            _search.isEmpty
                                ? 'No active members available.'
                                : 'No members match "$_search"',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: context.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(
                          spaceScreen, spaceSmall, spaceScreen, spaceXL),
                      itemCount: candidates.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 56),
                      itemBuilder: (ctx, i) {
                        final person = candidates[i];
                        final roleDesc = _describeRole(person);

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: spaceSmall, vertical: spaceMicro),
                          leading: IconMedallion.initial(
                            person.fullName,
                            size: MedallionSize.small,
                          ),
                          title: Text(
                            person.fullName,
                            style: AppTextStyles.bodyLarge.copyWith(
                              color: context.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            roleDesc,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: person.isRoofka
                                  ? context.accent
                                  : context.textSecondary,
                            ),
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: _busy ? null : () => _appoint(person),
                            child: const Text('Appoint'),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _describeRole(Profile p) {
    final parts = <String>[];
    if (p.isRoofka) {
      parts.add('Rufqa');
    } else {
      parts.add('Member');
    }
    if (p.isCircleIncharge) parts.add('Circle In-Charge');
    if (p.isPocketIncharge) parts.add('Pocket In-Charge');
    if (p.isBazmIncharge) parts.add('Bazm In-Charge');
    if (p.isFinanceRoofka) parts.add('Finance');
    if (p.isLibraryRoofka) parts.add('Library');
    if (p.phone != null && p.phone!.isNotEmpty) parts.add(p.phone!);
    return parts.join('  ·  ');
  }

  Future<void> _appoint(Profile target) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Appoint ${widget.scope.label}?',
      message:
          '${target.fullName} will become ${widget.scope.label} for ${widget.scopeName}.\n\n'
          'If someone already holds this role, they will be replaced.',
      actionLabel: 'Appoint',
      isDestructive: false,
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      AppFeedback.tap();
      // Auto-promote to roofka if not already roofka (since assign_role requires roofka rank)
      if (!target.isRoofka && !target.isNazim) {
        await ref
            .read(profileAdminProvider.notifier)
            .promoteToRoofka(target.id);
      }

      await ref.read(roleAssignmentProvider.notifier).assign(
            profileId: target.id,
            newRole: widget.scope.roleKey,
            circleId: widget.circleId,
            pocketId: widget.pocketId,
            bazmId: widget.bazmId,
          );

      // Invalidate relevant scopes
      if (widget.circleId != null) {
        ref.invalidate(circleByIdProvider(widget.circleId!));
        ref.invalidate(circleProfilesProvider(widget.circleId!));
      }
      if (widget.pocketId != null) {
        ref.invalidate(pocketByIdProvider(widget.pocketId!));
        ref.invalidate(pocketInchargeProvider(widget.pocketId!));
      }
      ref.invalidate(circlesNotifierProvider);
      ref.invalidate(pocketsNotifierProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            '${target.fullName} assigned as ${widget.scope.label} for ${widget.scopeName}.'),
        backgroundColor: colorSuccess,
      ));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not assign role: ${e.toString()}'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _relieve(Profile target) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Relieve from ${widget.scope.label}?',
      message:
          '${target.fullName} will be relieved of their responsibility as ${widget.scope.label}.',
      actionLabel: 'Relieve',
      isDestructive: true,
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      AppFeedback.tap();
      await ref.read(profileAdminProvider.notifier).clearRole(target.id);

      if (widget.circleId != null) {
        ref.invalidate(circleByIdProvider(widget.circleId!));
        ref.invalidate(circleProfilesProvider(widget.circleId!));
      }
      if (widget.pocketId != null) {
        ref.invalidate(pocketByIdProvider(widget.pocketId!));
        ref.invalidate(pocketInchargeProvider(widget.pocketId!));
      }
      ref.invalidate(circlesNotifierProvider);
      ref.invalidate(pocketsNotifierProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            '${target.fullName} relieved as ${widget.scope.label}.'),
      ));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not relieve role: ${e.toString()}'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
