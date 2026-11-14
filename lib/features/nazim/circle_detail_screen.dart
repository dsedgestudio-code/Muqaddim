import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../models/circle.dart';
import '../../models/profile.dart';
import '../../models/program.dart';
import '../../providers/circles_provider.dart';
import '../../providers/members_provider.dart';
import '../../providers/nazim_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../providers/programs_provider.dart';
import '../shared/program_period_screen.dart';
import '../shared/transfer_member.dart';
import '../../widgets/app_card.dart';
import '../../widgets/assign_incharge_sheet.dart';
import '../../widgets/confirm.dart';
import '../../widgets/avatar.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/rename_sheet.dart';
import '../../models/budget.dart';
import '../../widgets/budget_section.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// One circle, as the Nazim sees it.
///
/// This is where promotion happens. Unpromoted members (`role = 'member'`) live
/// here and nowhere else — they are absent from the Rufqa list until the Nazim
/// promotes one, at which point they appear there with this circle's name
/// beside them. Demotion sends them back here.
///
/// The pocket section grants no AUTHORITY over what it lists — a circle groups
/// pockets geographically only (CLAUDE.md rules 17, 29), and nothing here can
/// retire, rename or reassign one. Each card IS drillable, into the same
/// [PocketDetailScreen] the (now-removed) Bazm tab used to list — Circle is
/// the only org-structure tab left in the bottom nav, so this drill-down is
/// how a Nazim reaches a pocket's detail from here.
class CircleDetailScreen extends ConsumerWidget {
  final String circleId;

  const CircleDetailScreen({required this.circleId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final circleAsync = ref.watch(circleByIdProvider(circleId));
    final peopleAsync = ref.watch(circleProfilesProvider(circleId));
    final pockets = (ref.watch(pocketsNotifierProvider).valueOrNull ?? const [])
        .where((p) => p.circleId == circleId)
        .toList();

    final circle = circleAsync.valueOrNull;

    return Scaffold(
      appBar: AppHeader(
        title: circle?.name ?? 'Circle',
        // Says what this screen is FOR. Promotion happens here and nowhere
        // else, and the owner could not find it — it was a bare AppBar with a
        // circle's name on it and the action buried under two other sections.
        subtitle: 'Promote members to Rufqa',
        actions: [
          // Nazim only, and the database says the same: `circles_update_nazim`
          // is the sole UPDATE policy, and `set_circle_active()` checks
          // is_nazim(). Hidden until the circle loads — nothing to act on yet.
          if (circle != null)
            PopupMenuButton<String>(
              icon: Icon(Icons.menu_rounded, color: context.onHeader),
              onSelected: (choice) => switch (choice) {
                'rename' => _rename(context, ref, circle),
                _ => _setActive(context, ref, circle),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(
                  value: 'active',
                  child: Text(
                      circle.isActive ? 'Retire circle' : 'Restore circle'),
                ),
              ],
            ),
        ],
      ),
      body: peopleAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(circleProfilesProvider(circleId))),
        data: (people) {
          final roofka = people.where((p) => p.isRoofka).toList();
          final members = people.where((p) => p.isMember).toList();

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              // ── The circle itself ────────────────────────
              // 126: its own picture, monogram when unset. READ-ONLY here.
              // Only the circle's own In-Charge may set it — the owner's
              // decision, explicitly not the Nazim — so this screen shows the
              // picture and offers no way to change it. A camera badge the
              // server would refuse with 42501 is the dead-affordance defect
              // this project keeps finding, so there is none.
              if (circle != null)
                AppCard(
                  title: circle.name,
                  subtitle: circle.avatarUrl == null
                      ? 'No picture set — its In-Charge can add one.'
                      : 'Set by its In-Charge.',
                  leading: Avatar.entity(url: circle.avatarUrl, name: circle.name),
                ),

              // ── Who runs it ────────────────────────────────────────────
              SectionHeader(
                title: 'Circle In-Charge',
                actionLabel: roofka.where((p) => p.isCircleIncharge).isEmpty
                    ? 'Assign'
                    : 'Change',
                onAction: () => showAssignInchargeSheet(
                  context,
                  scope: AssignableScope.circle,
                  circleId: circleId,
                  scopeName: circle?.name ?? 'Circle',
                  currentHolder: roofka
                      .where((p) => p.isCircleIncharge)
                      .cast<Profile?>()
                      .firstOrNull,
                ),
              ),
              if (roofka.where((p) => p.isCircleIncharge).isEmpty)
                AppCard(
                  title: 'No In-Charge assigned',
                  subtitle: 'Tap to assign a Rufqa to run this circle.',
                  isAlert: true,
                  onTap: () => showAssignInchargeSheet(
                    context,
                    scope: AssignableScope.circle,
                    circleId: circleId,
                    scopeName: circle?.name ?? 'Circle',
                  ),
                )
              else
                for (final ic in roofka.where((p) => p.isCircleIncharge))
                  AppCard(
                    title: ic.fullName,
                    subtitle: 'Circle In-Charge · Tap to reassign',
                    leading:
                        Icon(Icons.shield_outlined, color: context.accent),
                    onTap: () => showAssignInchargeSheet(
                      context,
                      scope: AssignableScope.circle,
                      circleId: circleId,
                      scopeName: circle?.name ?? 'Circle',
                      currentHolder: ic,
                    ),
                  ),

              // ── Rufqa from this circle ────────────────────────────────
              SectionHeader(
                title: 'Rufqa  ·  ${roofka.length}',
                actionLabel: roofka.isEmpty ? null : 'See all',
                onAction: roofka.isEmpty
                    ? null
                    : () => context.go('${Routes.nazim}/members'),
              ),
              if (roofka.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text(
                    'Nobody from this circle has been promoted yet.',
                    style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                  ),
                )
              else
                for (final p in roofka)
                  AppCard(
                    title: p.fullName,
                    subtitle: _duty(p),
                    trailing: p.isActive
                        ? null
                        : const StatusBadge(
                            status: BadgeStatus.rejected,
                            customLabel: 'Inactive'),
                  ),

              // ── The promotion pool ─────────────────────────────────────
              BudgetSection(
                scope: BudgetScope.circle,
                scopeId: circleId,
                scopeName: 'this circle',
              ),

              SectionHeader(title: 'Members  ·  ${members.length}'),
              // ⚠️ THIS SCREEN COUNTS ACCOUNTS; THE IN-CHARGE'S COUNTS PEOPLE.
              //
              // Circle jama read 7 on the In-Charge's roster and 5 here, and
              // nothing on either screen explained the gap. Both are right:
              // this screen reads `profiles`, because promotion acts on an
              // account, and the roster reads `org_members`, which includes
              // people who have none — a pocket member promoted into a circle
              // keeps a NULL `profile_id` (rule 20), so they are real members
              // who simply cannot be made Rufqa yet.
              //
              // Saying so is the whole fix. Two numbers that disagree with no
              // explanation is how somebody concludes the app has lost their
              // members.
              _AccountlessNote(circleId: circleId, shown: members.length),
              if (members.isEmpty)
                const EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'No members yet',
                  subtitle:
                      'People appear here after the Circle In-Charge approves '
                      'their join request.',
                )
              else
                for (final p in members)
                  AppCard(
                    title: p.fullName,
                    subtitle: p.phone ?? 'Member',
                    // Was a raw CircleAvatar on `colorSurface` with `colorNavy`
                    // text — both light-mode constants, so in dark mode this
                    // was a near-white disc with navy initials on a #000521
                    // canvas. `Avatar` is the design system's medallion and
                    // shows their real photo when they have set one.
                    leading: Avatar.person(
                      url: p.avatarUrl,
                      name: p.fullName,
                      profileId: p.id,
                      size: MedallionSize.small,
                    ),
                    // ⚠️ THE BUTTON BECAME A MENU, on the owner's instruction.
                    // One row now carries everything the Nazim does about a
                    // person — promote, move, deactivate — instead of one
                    // action having a button and the other two living
                    // nowhere. Three-line icon, never three dots: his
                    // standing preference.
                    trailing: _MemberMenu(
                      person: p,
                      circleId: circleId,
                      onPromote: () => _promote(context, ref, p),
                    ),
                  ),

              // ── Pockets, drillable ──────────────────────────────────────
              SectionHeader(title: 'Pockets  ·  ${pockets.length}'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Text(
                  'Geographic grouping only — pockets answer to the Bazm '
                  'In-Charge. Tap one for its detail.',
                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                ),
              ),
              const SizedBox(height: spaceSmall),
              for (final pk in pockets)
                AppCard(
                  title: pk.name,
                  subtitle:
                      '${pk.memberCount} member${pk.memberCount == 1 ? '' : 's'}',
                  trailing: Icon(Icons.chevron_right,
                      color: context.textSecondary),
                  // Circle is now the only org-structure tab in the bottom
                  // nav (owner instruction, 2026-09-04) — this is how a
                  // pocket grouped under this circle is reached at all,
                  // beside NazimMoreScreen's org-wide "Pockets" tile.
                  onTap: () => context.push('${Routes.nazim}/bazm/${pk.id}'),
                ),

              // ── What the circle actually did ───────────────────────────
              //
              // ⚠️ THIS SECTION DID NOT EXIST. The Nazim's POCKET detail
              // listed programmes; their CIRCLE detail did not, and
              // `circleProgramsProvider` had been written for it and never
              // called. So the one screen the Nazim opens to judge a circle
              // showed who is in it and what it may spend, and nothing at all
              // about whether it meets — which is the only question the Rudad
              // is really asking.
              //
              // Activity sits last, as it does on every dashboard.
              _ProgramsSection(circleId: circleId, circleName: circle?.name),
            ],
          );
        },
      ),
    );
  }

  static String _duty(Profile p) {
    final parts = [
      if (p.isCircleIncharge) 'Circle In-Charge',
      if (p.isBazmIncharge) 'Bazm In-Charge',
      if (p.isPocketIncharge) 'Pocket In-Charge',
      if (p.isFinanceRoofka) 'Finance',
      if (p.isLibraryRoofka) 'Library',
    ];
    return parts.isEmpty ? 'Rufqa · unassigned' : parts.join(' · ');
  }

  Future<void> _promote(BuildContext context, WidgetRef ref, Profile p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Promote to Rufqa?'),
        content: Text(
          '${p.fullName} becomes a Rufqa and joins your Rufqa list. '
          'You can then give them a responsibility, or leave them unassigned.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Promote'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ref.read(profileAdminProvider.notifier).promoteToRoofka(p.id);
      ref.invalidate(circleProfilesProvider(circleId));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${p.fullName} is now a Rufqa.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().contains('Only Nazim')
            ? 'Only the Nazim can promote someone.'
            : 'Could not promote them.'),
        backgroundColor: colorRed,
      ));
    }
  }

  /// Retire the circle, or bring it back.
  ///
  /// The app's only delete. Nothing is removed — members, programs, Rudad and
  /// attendance all stay exactly where they are, and the circle simply leaves
  /// the lists and the registration picker. That is the whole point: a real
  /// DELETE cascades through pockets into `org_members` and takes the
  /// attendance history streaks are built from.
  ///
  /// The confirmation names the member count, because retiring a circle with
  /// people still in it is usually a mistake and the number is the fastest way
  /// to notice.
  Future<void> _setActive(
      BuildContext context, WidgetRef ref, Circle circle) async {
    final retiring = circle.isActive;
    final people =
        ref.read(circleProfilesProvider(circleId)).valueOrNull ?? const [];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            retiring ? 'Retire ${circle.name}?' : 'Restore ${circle.name}?'),
        content: Text(
          retiring
              ? 'It disappears from lists and from the registration picker, so '
                  'nobody new can join it. Its ${people.length} '
                  '${people.length == 1 ? "person" : "people"}, programs and '
                  'Rudad are all kept, and you can restore it at any time.\n\n'
                  'Pockets grouped under it are NOT retired — they belong to '
                  'the Bazm In-Charge.'
              : 'It reappears in lists and in the registration picker.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: retiring
                ? FilledButton.styleFrom(backgroundColor: colorRed)
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(retiring ? 'Retire' : 'Restore'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ref
          .read(circlesNotifierProvider.notifier)
          .setActive(circle.id, !retiring);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(retiring
            ? '${circle.name} retired. Restore it from the circles list.'
            : '${circle.name} is active again.'),
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().contains('Only the Nazim')
            ? 'Only the Nazim can retire a circle.'
            : 'Could not update the circle.'),
        backgroundColor: colorRed,
      ));
    }
  }

  /// Rename the circle. The description is passed through untouched —
  /// `updateCircle` writes both columns, so omitting it would blank it.
  Future<void> _rename(
      BuildContext context, WidgetRef ref, Circle circle) async {
    final name = await showRenameSheet(
      context: context,
      title: 'Rename circle',
      label: 'Circle name',
      initial: circle.name,
    );
    if (name == null) return;

    try {
      await ref
          .read(circlesNotifierProvider.notifier)
          .updateCircle(circle.id, name, circle.description);
      // circleById is a separate family provider — updateCircle invalidates the
      // list it lives beside, not this screen's own read.
      ref.invalidate(circleByIdProvider(circleId));
    } catch (e) {
      if (!context.mounted) return;
      // `circles.name` is UNIQUE — a clash is a normal mistake, not a fault.
      final dup = e.toString().contains('23505');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(dup
            ? 'A circle with that name already exists.'
            : 'Could not rename the circle.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

/// This circle's programmes — this month, with the rest a tap away.
///
/// Its own widget so that watching a query here rebuilds this band and not the
/// whole detail screen, which is otherwise entirely static once the people
/// have loaded.
///
/// One year, never the whole history: `programs` is a ledger, and the number
/// shown is a month. See [ProgramPeriodScreen] for why the query is a year
/// wide when the section is a month deep.
class _ProgramsSection extends ConsumerWidget {
  final String circleId;
  final String? circleName;

  const _ProgramsSection({required this.circleId, this.circleName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final programs = ref
            .watch(programsInYearProvider(year: now.year, circleId: circleId))
            .valueOrNull ??
        const <Program>[];

    final thisMonth = programs
        .where((p) => p.heldOn.month == now.month)
        .toList()
      ..sort((a, b) => b.heldOn.compareTo(a.heldOn));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Programmes this month  ·  ${thisMonth.length}',
          actionLabel: 'See all',
          onAction: () => ProgramPeriodScreen.open(
            context,
            circleId: circleId,
            scopeName: circleName ?? 'Circle',
          ),
        ),
        if (thisMonth.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Text(
              // A quiet month is not a fault, and the Nazim is the last person
              // who should be told one is. It says what happened and where the
              // rest is, and leaves the judgement to them.
              programs.isEmpty
                  ? 'Nothing logged in ${now.year} yet.'
                  : 'Nothing logged this month. Earlier months are under '
                      '"See all".',
              style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
            ),
          )
        else
          for (final p in thisMonth.take(3))
            AppCard(
              title: p.name,
              subtitle: '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}'
                  '  ·  logged by ${p.loggedByName}',
              trailingText: '${p.attendance}',
            ),
      ],
    );
  }
}

/// "Two more are on the roster without an app account."
///
/// Its own widget so the extra query rebuilds this line and not the screen,
/// and so it disappears entirely when there is nothing to say — a note that
/// reads "0 members have no account" is noise on every circle that is fine.
class _AccountlessNote extends ConsumerWidget {
  final String circleId;

  /// How many this screen already listed, so the note can give the total
  /// rather than a second number to reconcile.
  final int shown;

  const _AccountlessNote({required this.circleId, required this.shown});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster =
        ref.watch(circleRosterCountProvider(circleId)).valueOrNull ?? 0;
    final missing = roster - shown;
    if (missing <= 0) return const SizedBox.shrink();

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, 0, spaceScreen, spaceSmall),
      child: Text(
        '$missing more ${missing == 1 ? 'person is' : 'people are'} on the '
        "In-Charge's roster without an app account, so $roster in total. They "
        'cannot be promoted until they register.',
        style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
      ),
    );
  }
}

/// Everything the Nazim does about one member of a circle, in one place.
///
/// ── ⚠️ COLOUR IS THE INDICATOR, AND EVERY ITEM ASKS ───────────────────────
/// The owner's instruction. Deactivating is red because it removes somebody's
/// access; promoting and moving are not, because they change where a person
/// stands rather than taking something away. Colour is never the only carrier
/// — each item says what it does in words, and each opens a confirmation that
/// names the person — but a destructive row that looks identical to the two
/// benign ones above it is a trap.
///
/// ⚠️ THREE LINES, NOT THREE DOTS. The owner's standing preference, and the
/// dead three-dot icon on the Rufqa list was deleted for promising an action
/// it did not have. This one has three.
class _MemberMenu extends ConsumerWidget {
  final Profile person;
  final String circleId;
  final VoidCallback onPromote;

  const _MemberMenu({
    required this.person,
    required this.circleId,
    required this.onPromote,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<int>(
      icon: Icon(Icons.menu_rounded, color: context.textSecondary),
      tooltip: 'Actions',
      onSelected: (v) async {
        switch (v) {
          case 0:
            onPromote();
          case 1:
            // ⚠️ THE NAZIM MOVES, HE DOES NOT ASK. `asNazim` picks
            // `move_member` over `request_member_transfer`, and the wording in
            // the sheet follows it — "moves straight away" rather than "will
            // be asked". A screen that said one and did the other would be
            // lying about which just happened.
            await sendMemberElsewhere(
              context,
              ref,
              profileId: person.id,
              personName: person.fullName,
              isPocket: false,
              currentScopeId: circleId,
              asNazim: true,
            );
          case 2:
            await _deactivate(context, ref);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 0, child: Text('Make Rufqa')),
        const PopupMenuItem(value: 1, child: Text('Move to another circle')),
        const PopupMenuItem(
          value: 2,
          child: Text('Deactivate account', style: TextStyle(color: colorRed)),
        ),
      ],
    );
  }

  Future<void> _deactivate(BuildContext context, WidgetRef ref) async {
    if (!await confirm(
      context,
      title: 'Deactivate ${person.fullName}?',
      body: 'They keep their login but lose every permission immediately. '
          'Nothing is deleted, and you can bring them back.',
      verb: 'Deactivate',
      danger: true,
    )) {
      return;
    }
    if (!context.mounted) return;

    try {
      await ref.read(profileAdminProvider.notifier).setActive(person.id, false);
      ref.invalidate(circleProfilesProvider(circleId));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${person.fullName} is deactivated.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(transferError(e)),
        backgroundColor: colorRed,
      ));
    }
  }
}
