import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/search_query.dart';
import '../../providers/nazim_provider.dart';
import 'roofka_detail_screen.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';
import '../shared/role_shell.dart';

enum _RoofkaFilter {
  all('All'),
  unassigned('Unassigned'),
  circleIc('Circle ICs'),
  bazmIc('Bazm IC'),
  pocketIc('Pocket ICs'),
  finance('Finance'),
  library('Library'),
  inactive('Inactive');

  final String label;
  const _RoofkaFilter(this.label);

  bool matches(RoofkaEntry e) {
    final p = e.profile;
    // Inactive people are hidden from every other filter — otherwise a revoked
    // account keeps appearing among the working staff.
    if (this != _RoofkaFilter.inactive && !p.isActive) return false;

    return switch (this) {
      _RoofkaFilter.all => true,
      _RoofkaFilter.unassigned => e.isUnassigned,
      _RoofkaFilter.circleIc => p.isCircleIncharge,
      _RoofkaFilter.bazmIc => p.isBazmIncharge,
      _RoofkaFilter.pocketIc => p.isPocketIncharge,
      _RoofkaFilter.finance => p.isFinanceRoofka,
      _RoofkaFilter.library => p.isLibraryRoofka,
      _RoofkaFilter.inactive => !p.isActive,
    };
  }
}

/// The Nazim's Rufqa list: who they are, where they sit, what they do.
///
/// PROMOTED PEOPLE ONLY. An ordinary circle member never appears here — they
/// live in their circle's member list, and the Nazim promotes them from the
/// circle drill-down. That keeps this screen a roster of the people who
/// actually hold rank, rather than a directory of everyone who ever signed up.
class NazimMembersScreen extends ConsumerStatefulWidget {
  const NazimMembersScreen({super.key});

  @override
  ConsumerState<NazimMembersScreen> createState() => _NazimMembersScreenState();
}

class _NazimMembersScreenState extends ConsumerState<NazimMembersScreen> {
  _RoofkaFilter _filter = _RoofkaFilter.all;
  SearchQuery _query = SearchQuery.empty;
  bool _exporting = false;

  /// Exports the WHOLE Rufqa list, not the current filter.
  ///
  /// A filtered export is a trap: the file looks like a roster, gets emailed
  /// on, and silently omits everyone the chips happened to be hiding. The
  /// Status and Responsibility columns let the recipient filter it themselves.
  ///
  /// No phone or email column. This is a rank roster, and the Nazim's contact
  /// details for every In-Charge in the organisation are not something to
  /// hand to a share sheet by default.
  Future<void> _export(List<RoofkaEntry> entries) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('roofka'),
        shareText: 'Rufqa',
        rows: [
          const ['Name', 'Status', 'Responsibility', 'Circle', 'Pocket'],
          for (final e in entries)
            [
              e.profile.fullName,
              e.profile.isActive ? 'Active' : 'Inactive',
              e.responsibilities.isEmpty
                  ? 'Unassigned'
                  : e.responsibilities.join(' / '),
              e.circleName ?? '',
              e.pocketName ?? '',
            ],
        ],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build the export.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final listAsync = ref.watch(roofkaListProvider);

    return Scaffold(
      appBar: AppHeader(
        title: 'Rufqa',
        actions: [
          CsvExportButton(
            hasData: (listAsync.valueOrNull ?? const []).isNotEmpty,
            isLoading: _exporting,
            onExport: () => _export(listAsync.valueOrNull ?? const []),
          ),
        ],
        // The search lives INSIDE the gradient band. On the page it was an
        // orphaned strip between a flat bar and the first row, belonging to
        // neither; in the header it reads as part of the screen's identity.
        bottom: HeaderSearchField(
          hint: 'Search by name or circle',
          onChanged: (v) => setState(() => _query = SearchQuery(v)),
        ),
        bottomHeight: HeaderSearchField.height,
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              children: [
                for (final f in _RoofkaFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: spaceSmall),
                    child: ChoiceChip(
                      label: Text(f.label),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: listAsync.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                  e, () => ref.invalidate(roofkaListProvider)),
              data: (all) {
                final rows = all
                    .where(_filter.matches)
                    .where((e) => _query.matches(
                        [e.profile.fullName, e.scopeLabel],
                        phone: e.profile.phone))
                    .toList();

                if (rows.isEmpty) return _empty(all.isEmpty);

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
                  itemCount: rows.length,
                  itemBuilder: (_, i) => _RoofkaRow(entry: rows[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(bool noneAtAll) {
    if (noneAtAll) {
      return const EmptyState(
        illustration: EmptyStateArt.members,
        title: 'No Rufqa yet',
        subtitle:
            'Open a circle and promote a member to Rufqa. They will appear '
            'here once promoted.',
      );
    }
    return EmptyState(
      illustration: EmptyStateArt.members,
      title: _query.isNotEmpty
          ? 'Nobody matches "$_query"'
          : _filter == _RoofkaFilter.unassigned
              ? 'Every Rufqa holds a responsibility'
              : _filter == _RoofkaFilter.inactive
                  ? 'No deactivated accounts'
                  : 'Nobody holds ${_filter.label}',
      subtitle: 'Try another filter or clear the search.',
    );
  }
}

class _RoofkaRow extends ConsumerWidget {
  final RoofkaEntry entry;
  const _RoofkaRow({required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = entry.profile;
    final duty =
        entry.isUnassigned ? 'Unassigned' : entry.responsibilities.join(' · ');

    // ⚠️ NO `Opacity` WIDGET. It used to wrap this row so inactive people read
    // as switched off, but `Opacity` forces an offscreen buffer (`saveLayer`)
    // per use — on a roster that is one buffer PER ROW, every frame, on the
    // cheap phones this runs on. The medallion already carries the inactive
    // state in its own colour and the row carries an "Inactive" badge, so the
    // dimming was the third signal and by far the most expensive one.
    return AppCard(
      title: p.fullName,
      // "where · what" — the two things the Nazim scans for.
      subtitle: '${entry.scopeLabel}  ·  $duty',
      // The shared medallion, not a CircleAvatar: a circle sitting in a
      // column of rounded squares reads as a foreign object, and this is the
      // same frame the cockpit tiles use.
      leading: IconMedallion.initial(
        p.fullName,
        inactive: !p.isActive,
        color: entry.isUnassigned ? null : context.highlight,
      ),
      trailing: !p.isActive
          ? const StatusBadge(
              status: BadgeStatus.rejected, customLabel: 'Inactive')
          : p.isInHandover
              ? const StatusBadge(
                  status: BadgeStatus.pending, customLabel: 'Handover')
              : entry.isUnassigned
                  ? const StatusBadge(
                      status: BadgeStatus.pending, customLabel: 'Unassigned')
                  // ⚠️ NOTHING, AND THAT IS THE FIX. This slot held a menu
                  // icon that was not a menu: it did nothing when tapped, the
                  // row opened the detail screen underneath it, and the actual
                  // actions live in a menu ON that screen. Reported by the
                  // owner — "when I click it, it does nothing, it's just there
                  // for design" — and he is right that the answer is to delete
                  // it rather than restyle it. An affordance that promises an
                  // action it does not have is worse than an empty corner.
                  : null,
      // ⚠️ THE ROW OPENS THE PERSON, NOT A MENU.
      //
      // It used to open the actions sheet directly, which meant the Nazim
      // decided somebody's responsibility with none of the evidence on screen
      // — no attendance, no streak, no titles, no programmes. All of it
      // existed in `MemberDetailScreen`, which the Circle In-Charge's roster
      // has always drilled into and this list never did.
      //
      // The actions did not move far: they are behind the ⋮ on the detail's
      // own app bar, one tap deeper and next to the facts they depend on.
      onTap: () => RoofkaDetailScreen.open(
        context,
        profile: p,
        scopeLabel: entry.scopeLabel,
        dutyLabel: duty,
        onActions: () => _showActions(context, ref),
      ),
    );
  }

  void _showActions(BuildContext context, WidgetRef ref) {
    final p = entry.profile;

    showModalBottomSheet<void>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(spaceStandard),
              child: Column(
                children: [
                  Text(p.fullName, style: AppTextStyles.headlineMedium),
                  Text(entry.scopeLabel, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(entry.isUnassigned
                  ? 'Assign a responsibility'
                  : 'Change responsibility'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('${Routes.nazim}/roles?profile=${p.id}');
              },
            ),
            // ⚠️ "Edit name and phone" HAS BEEN REMOVED. BUILD_18 item 8.
            //
            // A person's name is their own. It was editable here because
            // `profiles_update_nazim` (`00_schema.sql:834`) admitted the Nazim
            // to anybody's row and `full_name` sits inside the column grant —
            // so this sheet quietly had the power to rewrite anyone's identity.
            // `111` drops that policy, which means this control would now fail
            // silently, affecting zero rows and reporting success.
            //
            // Everyone edits their own name and phone from their own profile
            // screen, which is reachable by every role since the shared More
            // tiles went in. Correcting somebody else's typo is a conversation,
            // not a permission.
            if (!entry.isUnassigned)
              ListTile(
                leading: const Icon(Icons.remove_circle_outline),
                title: const Text('Clear responsibility'),
                subtitle: const Text('Stays a Rufqa, holds nothing'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _run(
                      context,
                      ref,
                      'Clear responsibility?',
                      '${p.fullName} stays a Rufqa but loses every In-Charge '
                          'role and department.',
                      () => ref
                          .read(profileAdminProvider.notifier)
                          .clearRole(p.id));
                },
              ),
            ListTile(
              leading: const Icon(Icons.south_west, color: colorRed),
              title: const Text('Demote to member',
                  style: TextStyle(color: colorRed)),
              subtitle: const Text('Leaves this list, returns to their circle'),
              onTap: () {
                Navigator.of(ctx).pop();
                _run(
                    context,
                    ref,
                    'Demote to member?',
                    '${p.fullName} stops being a Rufqa. Any responsibility is '
                        'cleared, and they are managed from their circle again.',
                    () => ref
                        .read(profileAdminProvider.notifier)
                        .demoteToMember(p.id));
              },
            ),
            ListTile(
              leading: Icon(
                p.isActive ? Icons.block : Icons.check_circle_outline,
                color: p.isActive ? colorRed : context.accent,
              ),
              title: Text(
                p.isActive ? 'Deactivate account' : 'Reactivate account',
                style: TextStyle(color: p.isActive ? colorRed : context.accent),
              ),
              subtitle: Text(p.isActive
                  ? 'Keeps the account, removes all authority'
                  : 'Restores their access'),
              onTap: () {
                Navigator.of(ctx).pop();
                _run(
                  context,
                  ref,
                  p.isActive ? 'Deactivate this account?' : 'Reactivate?',
                  p.isActive
                      ? '${p.fullName} keeps their login but loses every '
                          'permission immediately. Nothing is deleted, so this '
                          'can be undone.'
                      : '${p.fullName} regains access with the role they held.',
                  () => ref
                      .read(profileAdminProvider.notifier)
                      .setActive(p.id, !p.isActive),
                  danger: p.isActive,
                );
              },
            ),
            const SizedBox(height: spaceSmall),
          ],
        ),
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    String title,
    String body,
    Future<void> Function() action, {
    /// ⚠️ FALSE FOR A RESTORE. Reactivating somebody gives an account back;
    /// painting that verb red would warn about the one action here that undoes
    /// harm rather than doing it.
    bool danger = true,
  }) async {
    // ⚠️ THE SHARED CONFIRM, AND THE VERB IS THE TITLE'S OWN. This used to
    // offer a button that said "Confirm" for every one of these — demote,
    // deactivate, clear a responsibility — so the only thing distinguishing
    // "stop being a Rufqa" from "lose every permission" was a sentence above a
    // word that said nothing. Every one of these changes somebody's authority,
    // so every one is `danger`.
    if (!await confirm(
      context,
      title: title,
      body: body,
      verb: title.replaceAll('?', ''),
      danger: danger,
    )) {
      return;
    }

    try {
      await action();
    } catch (e) {
      if (!context.mounted) return;
      final text = e.toString();
      // Surface the RPC's own guards rather than a raw Postgres error.
      final message = text.contains('Only Nazim')
          ? 'Only the Nazim can do that.'
          : text.contains('deactivate yourself')
              ? 'You cannot deactivate your own account.'
              : text.contains('Cannot deactivate a Nazim') ||
                      text.contains('rank of a Nazim')
                  ? 'A Nazim cannot be changed this way.'
                  : text.contains('Promote this person to Rufqa')
                      ? 'Promote them to Rufqa first.'
                      : 'That did not work. Try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: colorRed),
      );
    }
  }

}
