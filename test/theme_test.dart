import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';

// BUILD_00's acceptance criteria, as runnable assertions.
// No Supabase or Hive here — theme.dart must stand on its own.

void main() {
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
