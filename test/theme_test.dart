import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';

// BUILD_00's acceptance criteria, as runnable assertions.
// No Supabase or Hive here — theme.dart must stand on its own.

void main() {
  backgroundColoursAreNotTextColours();

  test('both themes build without throwing', () {
    expect(buildAppTheme(), isA<ThemeData>());
    expect(buildDarkTheme(), isA<ThemeData>());
  });

  test('light theme wires the documented palette', () {
    final t = buildAppTheme();
    expect(t.colorScheme.primary, colorPrimary);
    expect(t.colorScheme.secondary, colorAccent);
    expect(t.colorScheme.error, colorRed);
    expect(t.scaffoldBackgroundColor, colorSurface);
    expect(t.useMaterial3, isTrue);
  });

  test('dark theme is actually dark and keeps the accent', () {
    final t = buildDarkTheme();
    expect(t.brightness, Brightness.dark);
    expect(t.scaffoldBackgroundColor, colorDarkBg);
    // The dark palette (design_refs/dark mode.jpg) tops out at #2078CF, and
    // that is the dark scheme's primary — NOT colorPrimary, which BUILD_00
    // predates the palette in claiming. colorAccent is shared by both.
    expect(t.colorScheme.primary, colorDarkAccent);
    expect(t.colorScheme.secondary, colorAccent);
  });

  test('both font families are declared', () {
    // Body default is Inter; Poppins comes in via the display/headline styles.
    expect(buildAppTheme().textTheme.bodyLarge?.fontFamily, 'Inter');
    expect(AppTextStyles.displayLarge.fontFamily, 'Poppins');
    expect(AppTextStyles.headlineLarge.fontFamily, 'Poppins');
    expect(AppTextStyles.bodyLarge.fontFamily, 'Inter');
    expect(AppTextStyles.labelSmall.fontFamily, 'Inter');
  });

  test('hero and number styles are white — they sit on the navy hero card', () {
    expect(AppTextStyles.numberLarge.color, colorWhite);
    expect(AppTextStyles.numberMedium.color, colorWhite);
    expect(AppTextStyles.heroGreeting.color, colorWhite);
    expect(AppTextStyles.heroName.color, colorWhite);
  });

  test('spaceScreen is 20 — the 20px screen padding rule', () {
    // CLAUDE.md rule 3: 20px horizontal padding on every screen, no exceptions.
    expect(spaceScreen, 20.0);
  });
}

/// ⚠️ A BACKGROUND COLOUR MUST NEVER COLOUR TEXT.
///
/// `colorNavy` is `#03045E`. In dark mode the ground is `#02060E` and cards are
/// `#0D1728` — so navy text on a themed surface is invisible, at roughly 1:1.
/// This is not hypothetical: it shipped twice. The Islamic date screen's month
/// header, and its 72pt day number, were both navy on navy and read as a
/// layout bug rather than a colour one, because the text simply was not there.
///
/// `copyWith(color:` on a text style is by definition text, so this rule can be
/// checked exactly rather than guessed at. Text that should be primary reads
/// `context.textPrimary`, which resolves per theme.
void backgroundColoursAreNotTextColours() {
  test('no background token is used as a text colour', () {
    // Banded surfaces are the legitimate exception: a widget that paints its
    // OWN ground in both themes knows what its text sits on, and the theme's
    // onSurface would be the wrong answer there. Each one carries a comment
    // saying so at the call site.
    const documentedExceptions = {
      // "Navy on the light cyan fill — deliberately not the theme's onSurface,
      // since this banner keeps its own light ground in both themes."
      'lib/widgets/announcement_banner.dart',
    };

    final offenders = <String>[];

    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
      final relative = file.path.replaceAll(r'\', '/');
      if (documentedExceptions.any(relative.endsWith)) continue;

      // Normalised on read: `core.autocrlf=true` on Windows gives CRLF, and a
      // scan keyed to '\n' silently matches nothing — the exact way an earlier
      // guard test in this repo cried wolf on three healthy RPCs.
      final source = file.readAsStringSync().replaceAll('\r\n', '\n');

      for (final token in const ['colorNavy', 'colorTextPrimary']) {
        // Only inside a copyWith's colour argument. `color: colorNavy` on a
        // Container or a shadow is correct and must not trip this.
        final pattern = RegExp(r'copyWith\(\s*color:\s*' + token + r'\b');
        if (pattern.hasMatch(source)) {
          offenders.add('$relative → copyWith(color: $token)');
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'these colour TEXT with a token meant for backgrounds, so the '
            'text vanishes in dark mode. Use `context.textPrimary`, which '
            'resolves per theme. If a widget genuinely paints its own ground '
            'in both themes, add it to `documentedExceptions` above with the '
            'reason.\n  ${offenders.join('\n  ')}');
  });
}
