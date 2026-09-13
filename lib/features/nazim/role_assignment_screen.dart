import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/bazm.dart';
import '../../models/circle.dart';
import '../../models/pocket.dart';
import '../../models/profile.dart';
import '../../providers/bazms_provider.dart';
import '../../providers/circles_provider.dart';
import '../../providers/nazim_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';

/// The roles the Nazim can grant. Values match `assign_role()`'s whitelist
/// exactly — anything else is rejected server-side.
enum AssignableRole {
  circleIncharge('circle_incharge', 'Circle In-Charge', needsCircle: true),
  bazmIncharge('bazm_incharge', 'Bazm In-Charge', needsBazm: true),
  pocketIncharge('pocket_incharge', 'Pocket In-Charge', needsPocket: true),
  finance('finance', 'Finance Rufqa'),
  library('library', 'Library Rufqa'),
  roofka('roofka', 'General Rufqa (clear role)');

  final String value;
  final String label;
  final bool needsCircle;
  final bool needsPocket;

  /// ⚠️ REQUIRED SINCE PATCH 131. `assign_role()` now REFUSES a
  /// `bazm_incharge` with no bazm, and it refuses for a reason: every
  /// Bazm-scoped policy keys on `bazm_id = my_bazm_id()`, so an In-Charge
  /// appointed without one would open the app to nothing — no pockets, no
  /// programmes, no expenses — and no error explaining why.
  final bool needsBazm;

  const AssignableRole(
    this.value,
    this.label, {
    this.needsCircle = false,
    this.needsPocket = false,
    this.needsBazm = false,
  });
}

/// Assign a system role.
///
/// ⚠️ This screen NEVER writes profile flags. It calls the `assign_role()` RPC
/// (CLAUDE.md rule 10), which is the only path the database permits: UPDATE on
/// `profiles` is granted on full_name and phone alone, and a trigger rejects
/// any privilege change that did not come from that function.
///
/// The RPC is atomic — it demotes the outgoing holder and promotes the new one
/// in one transaction with row locks, so a role is never held by two people or
/// by nobody. That is also why the confirmation below warns about replacement:
/// it is a transfer, not an addition.
class RoleAssignmentScreen extends ConsumerStatefulWidget {
  final String profileId;

  const RoleAssignmentScreen({required this.profileId, super.key});

  @override
  ConsumerState<RoleAssignmentScreen> createState() =>
      _RoleAssignmentScreenState();
}

class _RoleAssignmentScreenState extends ConsumerState<RoleAssignmentScreen> {
  AssignableRole? _role;
  String? _circleId;
  String? _pocketId;
  String? _bazmId;
  bool _busy = false;
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    final profilesAsync = ref.watch(allProfilesProvider);
    final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];
    final pockets = ref.watch(pocketsNotifierProvider).valueOrNull ?? const [];
    final bazms = ref.watch(bazmsNotifierProvider).valueOrNull ?? const [];

    return Stack(
      children: [
        Scaffold(
          appBar: const AppHeader(title: 'Assign Role'),
          body: profilesAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) =>
                ErrorState.fromError(e, () => ref.invalidate(allProfilesProvider)),
            data: (profiles) {
              final target = profiles
                  .where((p) => p.id == widget.profileId)
                  .cast<Profile?>()
                  .firstWhere((_) => true, orElse: () => null);

              if (target == null) {
                return const Center(child: Text('That profile no longer exists.'));
              }

              return ListView(
                padding: const EdgeInsets.all(spaceScreen),
                children: [
                  _CurrentRole(profile: target),
                  const SizedBox(height: spaceLarge),
                  const Text('New role', style: AppTextStyles.headlineMedium),
                  const SizedBox(height: spaceSmall),

                  // RadioGroup owns the selection; RadioListTile.groupValue and
                  // onChanged were deprecated after Flutter 3.32.
                  RadioGroup<AssignableRole>(
                    groupValue: _role,
                    // RadioGroup.onChanged is non-nullable, so the busy guard
                    // lives inside rather than disabling the callback.
                    onChanged: (v) {
                      if (_busy) return;
                      setState(() {
                        _role = v;
                        // Clear a scope that no longer applies, or a stale id
                        // would ride along with the next role.
                        if (!(v?.needsCircle ?? false)) _circleId = null;
                        if (!(v?.needsPocket ?? false)) _pocketId = null;
                        if (!(v?.needsBazm ?? false)) _bazmId = null;
                      });
                    },
                    child: Column(
                      children: [
                        for (final r in AssignableRole.values)
                          RadioListTile<AssignableRole>(
                            value: r,
                            title: Text(r.label),
                            contentPadding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                  ),

                  if (_role?.needsCircle ?? false) ...[
                    const SizedBox(height: spaceStandard),
                    _CirclePicker(
                      circles: circles,
                      value: _circleId,
                      onChanged: (v) => setState(() => _circleId = v),
                    ),
                  ],

                  if (_role?.needsPocket ?? false) ...[
                    const SizedBox(height: spaceStandard),
                    _PocketPicker(
                      pockets: pockets,
                      value: _pocketId,
                      onChanged: (v) => setState(() => _pocketId = v),
                    ),
                  ],

                  if (_role?.needsBazm ?? false) ...[
                    const SizedBox(height: spaceStandard),
                    _BazmPicker(
                      bazms: bazms,
                      value: _bazmId,
                      onChanged: (v) => setState(() => _bazmId = v),
                    ),
                  ],

                  const SizedBox(height: spaceLarge),
                  if (_role != null) _ReplacementWarning(role: _role!),
                  const SizedBox(height: spaceLarge),

                  PrimaryButton(
                    label: 'Assign Role',
                    isLoading: _busy,
                    onPressed: _canSubmit ? () => _confirm(target) : null,
                  ),
                ],
              );
            },
          ),
        ),
        if (_done)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Role assigned',
              onComplete: () {
                if (mounted) Navigator.of(context).pop();
              },
            ),
          ),
      ],
    );
  }

  bool get _canSubmit {
    if (_busy || _role == null) return false;
    if (_role!.needsCircle && _circleId == null) return false;
    if (_role!.needsPocket && _pocketId == null) return false;
    if (_role!.needsBazm && _bazmId == null) return false;
    return true;
  }

  Future<void> _confirm(Profile target) async {
    final role = _role!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign this role?'),
        content: Text(
          '${target.fullName} will become ${role.label}.\n\n'
          'If someone already holds this role they lose it immediately. They '
          'keep access for 24 hours as a handover period.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Assign'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(roleAssignmentProvider.notifier).assign(
            profileId: target.id,
            newRole: role.value,
            circleId: _circleId,
            pocketId: _pocketId,
            bazmId: _bazmId,
          );
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (!mounted) return;
      final text = e.toString();
      // Surface the RPC's own guard rails rather than a raw Postgres error.
      final message = text.contains('Only Nazim')
          ? 'Only the Nazim can assign roles.'
          : text.contains('does not exist')
              ? 'That circle or pocket no longer exists.'
              : text.contains('one_incharge_role')
                  ? 'Someone cannot hold two In-Charge roles at once.'
                  : 'Could not assign the role.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: colorRed),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _CurrentRole extends StatelessWidget {
  final Profile profile;
  const _CurrentRole({required this.profile});

  @override
  Widget build(BuildContext context) {
    final held = <String>[
      if (profile.isNazim) 'Nazim',
      if (profile.isCircleIncharge) 'Circle In-Charge',
      if (profile.isBazmIncharge) 'Bazm In-Charge',
      if (profile.isPocketIncharge) 'Pocket In-Charge',
      if (profile.isFinanceRoofka) 'Finance',
      if (profile.isLibraryRoofka) 'Library',
    ];

    return Container(
      padding: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        color: context.pillTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.accentSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(profile.fullName,
              style: AppTextStyles.headlineMedium.copyWith(color: context.textPrimary)),
          const SizedBox(height: spaceMicro),
          Text(
            held.isEmpty ? 'No responsibility assigned' : held.join(' · '),
            style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Which Bazm this In-Charge will run.
///
/// ⚠️ NOT OPTIONAL, unlike the circle and pocket pickers were before their
/// roles required them. See [AssignableRole.needsBazm] — the database
/// refuses the appointment without one.
class _BazmPicker extends StatelessWidget {
  final List<Bazm> bazms;
  final String? value;
  final ValueChanged<String?> onChanged;

  const _BazmPicker({
    required this.bazms,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: value,
        decoration: const InputDecoration(labelText: 'Bazm'),
        items: [
          for (final b in bazms)
            // Ellipsised for the same reason as the circle picker: a long
            // name has nothing to clip it inside the field.
            DropdownMenuItem(
              value: b.id,
              child:
                  Text(b.name, overflow: TextOverflow.ellipsis, maxLines: 1),
            ),
        ],
        onChanged: onChanged,
      );
}

class _CirclePicker extends StatelessWidget {
  final List<Circle> circles;
  final String? value;
  final ValueChanged<String?> onChanged;

  const _CirclePicker({
    required this.circles,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: value,
        decoration: const InputDecoration(labelText: 'Circle'),
        items: [
          for (final c in circles)
            // Same reason as the pocket picker below: a long circle name has
            // nothing to clip it inside the field.
            DropdownMenuItem(
              value: c.id,
              child: Text(c.name, overflow: TextOverflow.ellipsis, maxLines: 1),
            ),
        ],
        onChanged: onChanged,
      );
}

class _PocketPicker extends StatelessWidget {
  final List<Pocket> pockets;
  final String? value;
  final ValueChanged<String?> onChanged;

  const _PocketPicker({
    required this.pockets,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: value,
        decoration: const InputDecoration(labelText: 'Pocket'),
        items: [
          for (final p in pockets)
            DropdownMenuItem(
              value: p.id,
              // ⚠️ ELLIPSIS, NOT OVERFLOW. BUILD_18 item 26.
              // `DropdownButtonFormField` lays its selected item out in a Row
              // with a trailing icon and does not clip, so a pocket name plus a
              // circle name plus the separator ran off the field at 1.3 and 1.6
              // text scale. `layout_overflow_test` covers the confirm dialog on
              // this screen but never covered the pickers.
              child: Text(
                '${p.name}  ·  ${p.circleName}',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
        ],
        onChanged: onChanged,
      );
}

class _ReplacementWarning extends StatelessWidget {
  final AssignableRole role;
  const _ReplacementWarning({required this.role});

  @override
  Widget build(BuildContext context) {
    if (role == AssignableRole.roofka) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        color: colorRed.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorRed.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: colorRed, size: 20),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Text(
              'This replaces the current holder of ${role.label}. They lose '
              'the role immediately and keep access for 24 hours.',
              style: AppTextStyles.bodyMedium.copyWith(color: colorRed),
            ),
          ),
        ],
      ),
    );
  }
}
