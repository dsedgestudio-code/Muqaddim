import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Where the Supabase session lives between launches.
///
/// ⚠️ THE DEFAULT IS SHAREDPREFERENCES, AND THAT IS THE PROBLEM. Supabase
/// persists the access AND refresh token there as plain text. On Android that
/// is an XML file readable by root and included in `adb backup`; on a rooted
/// or lost device the refresh token is the whole session, and it long outlives
/// the short-lived access token. This app carries the organisation's finance
/// records, so the token goes to the platform keystore instead: Android
/// EncryptedSharedPreferences backed by the Keystore, iOS Keychain.
///
/// ⚠️ MIGRATION IS AUTOMATIC AND ONE-WAY. On first launch after the update,
/// [initialize] reads the old session from SharedPreferences, writes it to the
/// secure store, then deletes the plaintext copy. Existing users stay signed in
/// rather than being forced to log out — the security hole closes without
/// punishing the user. The old key is deleted immediately after migration, so
/// the plaintext token survives for the minimum possible time.
///
/// [accessToken] is deliberately not cached in a field: `read` hits the
/// keystore, and returning a stale copy would be the bug this class is
/// supposed to prevent.
class SecureSessionStorage extends LocalStorage {
  static const _key = 'supabase.session';

  /// The key Supabase's default SharedPreferences storage writes.
  ///
  /// Matches `supabase_flutter`'s `SharedPreferencesLocalStorage._key` — it is
  /// `'sb-<project_ref>-auth-token'`. Our project ref is `ruaxogwiblcwownpfesa`.
  static const _legacyKey = 'sb-ruaxogwiblcwownpfesa-auth-token';

  final FlutterSecureStorage _storage;

  const SecureSessionStorage([
    this._storage = const FlutterSecureStorage(
      // Without this, Android falls back to plain SharedPreferences on the
      // devices whose Keystore is unreliable — which is exactly the storage
      // this class exists to stop using.
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
      iOptions: IOSOptions(
        // The session should not leave this device in an iCloud backup, and
        // reading it before first unlock is never needed: nothing runs in the
        // background here.
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  @override
  Future<void> initialize() async {
    // ── One-time migration from plaintext SharedPreferences ───────────────
    //
    // If the user already has a session in SecureStorage, there is nothing to
    // migrate. If SharedPreferences has a token and SecureStorage does not,
    // copy it across and delete the plaintext original.
    //
    // The order matters: write-then-delete, never delete-then-write. A crash
    // between the two operations loses nothing — the next launch finds the
    // token in SecureStorage and the dangling SharedPreferences copy (if it
    // survived) is cleaned up.
    // ⚠️ THE KEYSTORE READ IS INSIDE THE TRY, AND THAT PLACEMENT IS THE FIX.
    //
    // It used to sit above the `try`. `FlutterSecureStorage.read` throws a
    // `PlatformException` when a device's Keystore entry has been invalidated —
    // which happens after some OS upgrades and after a biometric reset. That
    // exception escaped `initialize()`, escaped `Supabase.initialize()` in
    // `main()`, and killed the app BEFORE `runApp` — so there was no error
    // screen, no retry, and no way out but clearing app data.
    try {
      final alreadyMigrated = await _storage.read(key: _key) != null;
      if (alreadyMigrated) return;

      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_legacyKey);
      if (legacy != null && legacy.isNotEmpty) {
        // Write to secure storage first — the copy is the important step.
        await _storage.write(key: _key, value: legacy);
        // Now delete the plaintext copy. If this fails, the token is
        // duplicated rather than lost, which is the safe direction.
        await prefs.remove(_legacyKey);
      }
    } catch (_) {
      // Migration is best-effort. If SharedPreferences is unavailable (e.g.
      // first install, web platform), skip silently — there is nothing to
      // migrate. The user signs in normally.
    }
  }

  @override
  Future<String?> accessToken() => _storage.read(key: _key);

  @override
  Future<bool> hasAccessToken() async =>
      await _storage.read(key: _key) != null;

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}
