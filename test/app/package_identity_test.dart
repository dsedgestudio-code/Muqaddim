import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The app's identifier is spelled the way the organisation spells its name.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST IS PERMANENT ───────────────────────
///
/// `PRODUCT.md` carries one spelling rule in bold: **Jamiat, never Jamiyat**.
/// The package id shipped as `com.jamiyat.muqaddim` anyway — six files, all
/// agreeing with each other, none of them agreeing with the rule.
///
/// It went unnoticed because a package id is not a surface anybody designs.
/// It appears in the Play Store URL, in Android's app settings, and nowhere a
/// screenshot would ever catch it.
///
/// **And it cannot be changed after the first store release.** Google Play
/// treats the id as the app's identity: a new id is a new listing, with no
/// upgrade path, no reviews and no installs carried over. This was free to fix
/// on 2026-09-14 and would have been impossible a week after launch.
///
/// ⚠️ CHANGING IT AGAIN IS A FIREBASE CHANGE TOO. `google-services.json` and
/// `GoogleService-Info.plist` are issued by the Firebase console against a
/// package name. Editing the string in them locally satisfies the Gradle
/// plugin and does NOT create the app on Firebase's side — push has to be
/// re-registered there or notifications go quiet with no error. See
/// [[muqaddim-no-firebase]] and the TODO entry.
void main() {
  const id = 'com.jamiat.muqaddim';

  /// Every file that has to agree, and the line that has to carry the id.
  const carriers = <String, String>{
    'android/app/build.gradle.kts': 'namespace',
    'android/app/src/main/kotlin/com/jamiat/muqaddim/MainActivity.kt': 'package',
    'android/app/google-services.json': 'package_name',
    'ios/Runner/GoogleService-Info.plist': 'BUNDLE_ID',
    'ios/Runner.xcodeproj/project.pbxproj': 'PRODUCT_BUNDLE_IDENTIFIER',
    'lib/firebase_options.dart': 'iosBundleId',
  };

  test('every file that names the app agrees on $id', () {
    for (final entry in carriers.entries) {
      final file = File(entry.key);
      expect(file.existsSync(), isTrue,
          reason: '${entry.key} is where the package id lives. If it moved, '
              'this list moves with it.');
      expect(file.readAsStringSync(), contains(id),
          reason: '${entry.key} carries the id on its ${entry.value} line, '
              'and every one of these has to say the same thing or the build '
              'fails somewhere unhelpful.');
    }
  });

  test('⚠️ nothing anywhere still spells it Jamiyat', () {
    // The whole point. One file left behind is a build that fails with
    // "No matching client found for package name", which reads as a Firebase
    // problem and is a spelling problem.
    for (final path in carriers.keys) {
      expect(File(path).readAsStringSync().toLowerCase(), isNot(contains('jamiyat')),
          reason: '$path still has the old spelling');
    }
  });

  test('the Kotlin source sits in a folder matching its package', () {
    // Gradle does not care, but every IDE and every future contributor does,
    // and a package line that disagrees with its path is how the next rename
    // gets half-done.
    expect(
      Directory('android/app/src/main/kotlin/com/jamiyat').existsSync(),
      isFalse,
      reason: 'the old package folder is still on disk',
    );
  });
}
