import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/widgets/app_card.dart';

/// A trailing widget may take the width it needs, and not a pixel more.
///
/// ── ⚠️ WHAT THIS CAUGHT ───────────────────────────────────────────────────
///
/// `AppCard` wrapped its trailing widget in a bare `Flexible`, which defaults
/// to `flex: 1` — the same flex the title column's `Expanded` carries. A `Row`
/// splits its free space between equal flexes BEFORE asking anyone how big
/// they want to be, so a 24px chevron was handed half the row and then used
/// 24px of it. The other half was simply thrown away.
///
/// On a 390pt screen the title column measured 254pt with no trailing widget
/// and 135pt with a chevron: a 24px icon cost 119px. That is what truncated
/// "Promotions from …" and "Post news and reminders for your …" on every More
/// screen in all six roles, with a third of each card left blank, and what
/// wrapped a programme's date line while its attendance figure sat in the
/// middle of the row.
///
/// `flex: 0` makes the trailing widget a non-flex child: the `Row` lays it out
/// at its own size first and the title column takes everything left. The 45%
/// `ConstrainedBox` still caps it, which is what the `Flexible` was reached
/// for originally — see the second test, which is the one that must keep
/// passing.
void main() {
  /// Width of the title's own text box inside a 390pt card.
  Future<double> titleWidth(WidgetTester tester, {Widget? trailing}) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: AppCard(
          title: 'Promotions from your members',
          subtitle: 'Nothing waiting.',
          leading: const Icon(Icons.upload),
          trailing: trailing,
          onTap: () {},
        ),
      ),
    ));
    return tester.getSize(find.text('Promotions from your members')).width;
  }

  testWidgets('a chevron costs the title only its own width', (tester) async {
    final bare = await titleWidth(tester);
    final withChevron = await titleWidth(
      tester,
      trailing: const Icon(Icons.chevron_right, size: 24),
    );

    // The chevron is 24pt and `spaceMedium` of gap sits before it. Anything
    // beyond that is width the row allocated and nobody used. 40 is the icon
    // plus the gap plus a pixel of slack, not a tolerance chosen to pass.
    expect(
      bare - withChevron,
      lessThanOrEqualTo(40),
      reason: 'a 24pt trailing icon took ${(bare - withChevron).round()}pt '
          'from the title column',
    );
  });

  testWidgets('a wide trailing widget is still capped, at 1.6x text scale',
      (tester) async {
    // The reason the `Flexible` was there. A `StatusBadge`'s label grows with
    // the reader's text size, and an uncapped trailing widget pushed this row
    // 53px past its own edge. `flex: 0` must not give that back.
    tester.view.physicalSize = const Size(320 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
        child: Scaffold(
          body: AppCard(
            title: 'A programme with a name long enough to want the whole row',
            subtitle: 'And a subtitle under it.',
            trailing: const Text('Awaiting the In-Charge of the circle'),
            onTap: () {},
          ),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
  });
}
