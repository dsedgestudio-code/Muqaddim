import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A tab screen's FAB must not carry the default hero tag.
///
/// ⚠️ THIS IS A DIRECT CONSEQUENCE OF THE TAB RESTRUCTURE, AND IT THROWS.
///
/// `StatefulShellRoute.indexedStack` keeps EVERY branch mounted at once — that
/// is the whole point, it is what makes a tab switch an index change instead of
/// a rebuild. But it also means all of a role's tab screens exist in the tree
/// simultaneously, and `FloatingActionButton` defaults every instance to the
/// same hero tag. Pushing any route over the shell then asserts:
///
///     There are multiple heroes that share the same tag within a subtree.
///     ... multiple heroes had the following tag: <default FloatingActionButton
///     tag>
///
/// Before the restructure only one tab screen existed at a time, so the default
/// tag could never collide. Nothing in the diff mentioned heroes; the failure
/// arrived from a widget nobody edited.
///
/// It was found by walking the Library role's tabs and then opening the
/// leaderboard from More — two FABs alive (Books and Loans) and a push over
/// them. `flutter analyze` cannot see it, and no test that mounts ONE screen
/// ever can.
///
/// The marker for "this screen lives in a shell branch" is
/// `floatingActionButtonLocation: aboveNavCapsule` — the only reason a screen
/// needs that is to clear the nav capsule the shell draws.
void main() {
  test('every tab screen with a FAB sets an explicit heroTag', () {
    final offenders = <String>[];
    var checked = 0;

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
      final src = f.readAsStringSync();
      if (!src.contains('floatingActionButtonLocation: aboveNavCapsule')) {
        continue;
      }
      checked++;
      if (!src.contains('heroTag:')) offenders.add(f.path);
    }

    expect(checked, greaterThan(0),
        reason: 'no tab screens with a FAB found — has `aboveNavCapsule` been '
            'renamed? If so this guard is now inert, which is the failure '
            'mode it exists to prevent.');
    expect(offenders, isEmpty,
        reason: 'These screens sit in a shell branch and raise a FAB above the '
            'nav capsule, but leave it on the DEFAULT hero tag. Every branch '
            'of an indexedStack is mounted at once, so their FABs collide the '
            'moment anything is pushed over the shell:\n'
            '  ${offenders.join("\n  ")}');
  });
}
