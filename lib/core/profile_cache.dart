import 'dart:convert';

import 'package:hive/hive.dart';

import '../models/profile.dart';

/// The last profile the server gave us, kept on disk.
///
/// ── ⚠️ WHY: THE APP LOGGED PEOPLE OUT WHEN THE SIGNAL DROPPED ─────────────
///
/// The session itself has always survived offline — it lives in the platform
/// keystore. What did not survive was the PROFILE: `fetchCurrentProfile` is a
/// live PostgREST call, so with no network it threw, `currentProfileProvider`
/// went to an error state, and the router could not tell that apart from
/// "nobody is signed in". It sent people to `/login`, where they could not
/// sign in either, because signing in also needs the network.
///
/// Owner, 2026-09-14: *"whenever there's no internet it logs u out and i can't
/// use the app in the offline version and that is just wrong."*
///
/// ── ⚠️ KEYED BY USER ID, AND THAT IS A SECURITY PROPERTY ──────────────────
///
/// One phone gets handed around. If this box held "the profile" rather than
/// "this person's profile", the next person to open the app offline would be
/// shown the previous person's name, role and halqa — and the router would let
/// them into that person's dashboard. Roles here decide what the UI offers, so
/// that is a real escalation and not a cosmetic one.
///
/// It is cleared on sign-out as well. The id key is the backstop for the day
/// somebody adds a second sign-out path and forgets.
///
/// ⚠️ THE SERVER'S "NO" IS NOT A FAILURE. When the fetch succeeds and returns
/// no row — the account exists but has no profile, which is the waiting state —
/// the cache is CLEARED, not kept. Otherwise somebody whose profile was
/// withdrawn would keep their old role offline for ever.
abstract final class ProfileCache {
  static const String boxName = 'profile';

  static Box get _box => Hive.box(boxName);

  static String _key(String userId) => 'p:$userId';

  /// Remember [json] as the profile of [userId].
  ///
  /// Stored as the server's own JSON rather than as fields, so a schema change
  /// that `Profile.fromJson` already handles needs nothing here.
  static Future<void> save(String userId, Map<String, dynamic> json) =>
      _box.put(_key(userId), jsonEncode(json));

  /// What we last knew about [userId], or null.
  ///
  /// Never throws: a cache that can take the app down on launch is worse than
  /// no cache. A value that will not decode is deleted and treated as absent.
  static Profile? read(String userId) {
    final raw = _box.get(_key(userId));
    if (raw is! String) return null;
    try {
      return Profile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      _box.delete(_key(userId));
      return null;
    }
  }

  /// Forget [userId]. Called when the server says there is no profile.
  static Future<void> forget(String userId) => _box.delete(_key(userId));

  /// Forget everybody. Called on sign-out.
  static Future<void> clear() => _box.clear();
}
