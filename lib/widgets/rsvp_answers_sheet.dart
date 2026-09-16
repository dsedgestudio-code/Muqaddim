import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../providers/wall_provider.dart';
import 'error_state.dart';
import 'section_header.dart';
import 'shimmer_list.dart';

/// Who is coming, and who is not — BUILD_18 item 10b.
///
/// ⚠️ ANSWERS ARE PUBLIC BY DESIGN, not by oversight. `wall_rsvp_select` (99u)
/// lets anyone who can see the post see its answers, because an RSVP is a
/// commitment made to the people you are meeting — and knowing who else is
/// coming is most of the reason to answer at all. This screen shows exactly
/// what that policy already allows and nothing more.
///
/// Grouped in the order an In-Charge reads them: the ones who need a phone
/// call first, then who is coming, then the rest. A list sorted by name puts
/// the one row that needs acting on somewhere in the middle.
class RsvpAnswersSheet extends ConsumerWidget {
  final String postId;
  final String? programName;

  const RsvpAnswersSheet({
    required this.postId,
    this.programName,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String postId,
    String? programName,
  }) =>
      showModalBottomSheet<void>(
        context: context,
        // Above the floating nav capsule — see rootnav note in CHANGELOG.
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) =>
            RsvpAnswersSheet(postId: postId, programName: programName),
      );

  static const _order = [
    RsvpAnswer.callMe,
    RsvpAnswer.yes,
    RsvpAnswer.late$,
    RsvpAnswer.maybe,
    RsvpAnswer.no,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(rsvpRespondersProvider(postId));

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceLarge, spaceScreen, 0),
              child: Text(programName ?? 'Answers',
                  style: AppTextStyles.headlineMedium),
            ),
            Flexible(
              child: async.when(
                loading: () => const ShimmerList(itemCount: 4, itemHeight: 44),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(spaceScreen),
                  child: ErrorState.fromError(
                      e, () => ref.invalidate(rsvpRespondersProvider(postId))),
                ),
                data: (people) {
                  if (people.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(spaceScreen),
                      child: Text('Nobody has answered yet.',
                          style: AppTextStyles.bodyLarge),
                    );
                  }
                  return ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: spaceLarge),
                    children: [
                      for (final answer in _order)
                        ...() {
                          final group = people
                              .where((p) => p.response == answer.value)
                              .toList();
                          // An empty group is omitted, not shown as a zero.
                          // "0 cannot make it" is a fact nobody needs and a
                          // heading that pushes the real ones down the screen.
                          if (group.isEmpty) return <Widget>[];
                          return [
                            SectionHeader(
                                title: '${answer.label}  ·  ${group.length}'),
                            for (final p in group)
                              ListTile(
                                dense: true,
                                leading: Icon(answer.icon,
                                    size: 20,
                                    color: answer == RsvpAnswer.callMe
                                        ? colorWarning
                                        : context.accent),
                                title: Text(p.name,
                                    style: AppTextStyles.bodyLarge),
                              ),
                          ];
                        }(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
