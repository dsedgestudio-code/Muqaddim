import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A `build` method renders. It must not also *do* things.
///
/// ⚠️ THIS IS THE TEST FOR A REGRESSION I SHIPPED, AND IT WAS INVISIBLE TO
/// EVERY OTHER CHECK.
///
/// `app.dart` called `ref.read(adhanSettingsProvider.notifier).refresh()`
/// directly from `build`. `refresh()` writes state, state writes rebuild the
/// widget, and the rebuild called `refresh()` again. On the web each turn also
/// reached a plugin with no browser implementation and threw. The result was a
/// console filling with errors on the **login screen**, before anyone had even
/// signed in.
///
/// `flutter analyze` was clean. All 577 tests passed. The only way to see it
/// was to open the app and look at the console — which is not a check, it is a
/// coincidence.
///
/// So this reads the source. A notifier method called from inside a `build`
/// body is the shape, and it is cheap to spot in text.
void main() {
  /// Methods that CHANGE something. Reading a notifier in build is fine — it
  /// is how a callback gets its handle. Calling one of these on it is not.
  const mutators = [
    'refresh(',
    'setState(',
    'invalidate(',
    'invalidateSelf(',
  ];

  test('no build method calls a mutating notifier method', () {
    final offenders = <String>[];

    for (final file in _dartFiles()) {
      final lines = file.readAsStringSync().split('\n');

      var depth = 0;
      var inBuild = false;

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];

        if (!inBuild && RegExp(r'\bWidget build\(BuildContext').hasMatch(line)) {
          inBuild = true;
          depth = 0;
        }
        if (!inBuild) continue;

        final opens = '{'.allMatches(line).length;
        final closes = '}'.allMatches(line).length;

        // ⚠️ DEPTH IS WHAT SEPARATES A BUG FROM A CALLBACK, AND IT IS THE ONLY
        // THING THAT DOES.
        //
        // A first pass looked for a closure marker on the SAME line, which is
        // wrong twice over — `ref.listen(p, (prev, next) {` and
        // `onRefresh: () async {` both open a closure whose body is on later
        // lines, and it reported them as offences. Both are correct code: a
        // mutator inside a callback runs when the user does something, not
        // while the frame is being built.
        //
        // The real bug was a BARE STATEMENT in the build body — depth 1, run on
        // every single build. Nothing else is flagged, which is why this test
        // is worth having rather than worth muting.
        final atStatementLevel = depth == 1 && opens == 0;

        depth += opens - closes;

        if (atStatementLevel && line.contains('.notifier)')) {
          for (final m in mutators) {
            if (line.contains(m)) {
              offenders.add('${file.path}:${i + 1}  ${line.trim()}');
              break;
            }
          }
        }

        if (depth <= 0 && i > 0) inBuild = false;
      }
    }

    expect(offenders, isEmpty,
        reason: 'A build method calls a notifier method that writes state. '
            'That rebuilds the widget, which calls it again — a loop the '
            'analyzer and the whole test suite cannot see. Move it to '
            'initState, a post-frame callback, or a ref.listen:\n'
            '  ${offenders.join("\n  ")}');
  });
}

Iterable<File> _dartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
