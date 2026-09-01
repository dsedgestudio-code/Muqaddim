import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/widgets/daily_hadith_card.dart';

/// ⚠️ THIS CARD FAILS SILENTLY BY DESIGN.
///
/// `_loadHadith` catches everything and renders `SizedBox.shrink()`, which is
/// right — a dashboard with a broken asset should not be a dashboard with a
/// red box on it. The cost is that the card can disappear from every screen in
/// the app and nothing anywhere says so. These are what stand between that and
/// nobody noticing.
///
/// The entries are injected rather than read from the bundle. Not for speed:
/// `rootBundle.loadString` is real asynchronous IO and `pumpAndSettle` does
/// not await it, so a card left to load its own asset draws nothing here and
/// the test would pass or fail for reasons unrelated to the card.
void main() {
  const sample = [
    {
      'id': 1,
      'category': 'general',
      'english_meaning': 'The believers most complete in faith are those best '
          'in character, and the best of you are those best to their families.',
      'urdu_meaning': 'اہلِ ایمان میں سب سے کامل وہ ہیں جن کے اخلاق اچھے ہوں۔',
      'narrator': 'Abu Hurairah',
      'collection': 'Tirmidhi',
      'reference': '1162',
    },
  ];

  Widget host() => MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: DailyHadithCard(hadiths: sample),
          ),
        ),
      );

  testWidgets('draws the passage and its label', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text("Today's Hadith"), findsOneWidget);
    expect(find.textContaining('best in character'), findsOneWidget);
  });

  testWidgets('is closed first, and holds the rest back', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Closed: no actions competing with the card's own tap, and no Urdu — the
    // whole point of the collapse is that the top of the dashboard stays short.
    expect(find.byTooltip('Copy'), findsNothing);
    expect(find.textContaining('اہلِ ایمان'), findsNothing);
    // The source belongs with the full passage, not with a clamped preview.
    expect(find.textContaining('Tirmidhi'), findsNothing);
  });

  testWidgets('opens, shows everything, and closes again', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text("Today's Hadith"));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Copy'), findsOneWidget);
    expect(find.byTooltip('Share'), findsOneWidget);
    expect(find.textContaining('اہلِ ایمان'), findsOneWidget);
    expect(find.textContaining('Tirmidhi'), findsOneWidget);

    await tester.tap(find.text("Today's Hadith"));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Copy'), findsNothing);
  });

  testWidgets('an empty list draws nothing rather than an empty card',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DailyHadithCard(hadiths: [])),
    ));
    await tester.pumpAndSettle();

    expect(find.text("Today's Hadith"), findsNothing);
  });
}
