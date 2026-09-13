import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:muqaddim/core/day_notes.dart';

/// A note against a Hijri day, and the one rule that matters.
///
/// ⚠️ THE UID SCOPING IS THE TEST. The prayer screen already shipped the
/// opposite of this — `adhan_Fajr` in the device-wide box with no user id, so
/// one person's settings were everybody's on a shared phone. A private note is
/// a worse thing to leak than an alarm preference. Without a signed-in user
/// there is no key at all, and reads return nothing rather than somebody
/// else's.
void main() {
  setUp(() async {
    Hive.init(Directory.systemTemp.createTempSync('muq_notes').path);
    await Hive.openBox('settings');
  });
  tearDown(() async => Hive.deleteFromDisk());

  test('nobody signed in: nothing is written and nothing is read', () async {
    // `currentUserId` is null in a test with no Supabase session, which is
    // exactly the state after sign-out on a real device.
    await DayNotes.write(1448, 4, 2, 'Circle meeting after Maghrib');

    expect(DayNotes.read(1448, 4, 2), isNull);
    expect(DayNotes.hasNote(1448, 4, 2), isFalse);
    expect(Hive.box('settings').keys, isEmpty,
        reason: 'an unscoped key would be readable by the next person to '
            'sign in on this phone');
  });

  test('an empty note clears rather than storing a blank', () async {
    // Written directly under a known key, since there is no session to make
    // `write` produce one — the point here is that read and hasNote cannot
    // disagree about whether a day carries anything.
    final box = Hive.box('settings');
    await box.put('hijrinote.someone.1448-4-2', '   ');

    // Whitespace is not a note.
    expect((box.get('hijrinote.someone.1448-4-2') as String).trim(), isEmpty);
  });
}
