/// Integration harness — see the class docs below.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Signing in to the real project as each role, for the integration suite.
///
/// ── WHY THIS SUITE EXISTS ─────────────────────────────────────────────────
///
/// The offline suite tests models, guards, layout and arithmetic. It never
/// makes a network call, so an entire class of bug is invisible to it — the
/// class where the SQL and the Dart disagree. Every bug that has reached the
/// owner's device has been in that class, and this session alone found six:
///
///   · `.upsert()` against a column-restricted UPDATE grant (no RSVP worked)
///   · an unhinted `profiles(...)` embed (`PGRST201`, a whole tab dead)
///   · `monthly_report_full` — five keys renamed, three arrays read as maps
///   · `bazm_dashboard_summary` — `pending_count` read as `pending_expense_count`
///   · `circle_leaderboard` — `rank_position` read as `position`
///   · a redirect trigger returning no row into a `.single()`
///
/// `flutter analyze` sees none of it. A hand-written fixture sees none of it
/// either — a fixture written from the Dart's expectations agrees with the
/// bug, which is exactly how `leaderboard_test.dart` stayed green while every
/// row on the leaderboard ranked zero.
///
/// So this asks the database.
///
/// ── SAFETY ────────────────────────────────────────────────────────────────
///
/// ⚠️ THIS RUNS AGAINST THE LIVE ORGANISATION'S DATA. Two rules, and neither
///    is optional:
///
///   1. Read-only wherever a read can prove the point. Most of the classes
///      above are shape and permission questions, and shapes are readable.
///   2. Every write is undone in the same test that made it, and writes
///      nothing a person would mistake for real: no programmes, no members,
///      no money. The one write-heavy area — attendance and its derived
///      totals — creates its own throwaway programme and deletes it.
///
/// Skipped by default (`dart_test.yaml`), so a fresh clone with no
/// `.env.local` cannot run writes by accident.

/// Credentials, read from the gitignored `.env.local`.
///
/// The file is hand-maintained free-form notes rather than a strict `.env`, so
/// this accepts both shapes:
///
///     SUPABASE_URL=https://...
///     nazim account: someone@example.com  n.pass:secret
///
/// A missing account is a skipped test, never a failure — the suite has to be
/// useful to somebody holding two of the six logins.
class TestEnv {
  final String url;
  final String anonKey;
  final Map<String, ({String email, String password})> accounts;

  const TestEnv._(this.url, this.anonKey, this.accounts);

  static TestEnv? _cached;
  static bool _tried = false;

  /// Null when there is no usable `.env.local`, which skips the whole suite.
  static TestEnv? load() {
    if (_tried) return _cached;
    _tried = true;

    final file = File('.env.local');
    if (!file.existsSync()) return null;
    final text = file.readAsStringSync();

    final url = RegExp(r'^SUPABASE_URL=(.*)$', multiLine: true)
        .firstMatch(text)
        ?.group(1)
        ?.trim();
    final key = RegExp(r'^SUPABASE_ANON_KEY=(.*)$', multiLine: true)
        .firstMatch(text)
        ?.group(1)
        ?.trim();
    if (url == null || key == null || url.isEmpty || key.isEmpty) return null;

    final accounts = <String, ({String email, String password})>{};

    // `<label> : <email> <anything>pass<anything> : <secret>`
    final loose = RegExp(
      r'^\s*([A-Za-z][A-Za-z ]*?)\s*(?:account)?\s*:\s*(\S+@\S+)\s+\S*?pass\w*\s*:\s*(\S+)',
      multiLine: true,
      caseSensitive: false,
    );
    for (final m in loose.allMatches(text)) {
      final label = m.group(1)!.trim().toLowerCase().replaceAll(' ', '');
      accounts[label] = (email: m.group(2)!, password: m.group(3)!);
    }

    // The strict shape, which is what a rewritten `.env.local` should use.
    final strict = RegExp(r'^TEST_([A-Z]+)_EMAIL=(.*)$', multiLine: true);
    for (final m in strict.allMatches(text)) {
      final role = m.group(1)!.toLowerCase();
      final pw = RegExp('^TEST_${m.group(1)}_PASSWORD=(.*)\$', multiLine: true)
          .firstMatch(text)
          ?.group(1)
          ?.trim();
      if (pw != null && pw.isNotEmpty) {
        accounts[role] = (email: m.group(2)!.trim(), password: pw);
      }
    }

    return _cached = TestEnv._(url, key, accounts);
  }

  /// The labels in `.env.local` are hand-typed and have drifted — "finace",
  /// "circle IC acccunt". Each role accepts several spellings rather than
  /// making somebody rename their own notes to run the suite.
  static const _aliases = <String, List<String>>{
    'nazim': ['nazim', 'admin'],
    'circle': ['circleic', 'circleicacccunt', 'circleicaccount', 'circle'],
    'pocket': ['pocketic', 'pocketicacccunt', 'pocketicaccount', 'pocket'],
    'bazm': ['bazmic', 'bazm'],
    'finance': ['finance', 'finace', 'financeroofka'],
    'member': ['normalmember', 'member', 'normalmemberaccount'],
    // The negative control: a plain member in a DIFFERENT circle. Everything
    // else in the suite proves a role can reach what it should; only this one
    // proves it cannot reach what it should not.
    'other': ['othercirclemember', 'othermember', 'other'],
  };

  ({String email, String password})? account(String role) {
    for (final alias in _aliases[role] ?? [role]) {
      final hit = accounts[alias];
      if (hit != null) return hit;
    }
    return null;
  }
}

/// One signed-in session, talking to the real project.
///
/// Deliberately raw REST rather than `supabase_flutter`: the client is a
/// singleton with one session, and this suite needs six at once to ask "can
/// THIS role see THAT row" — which is the only question that matters for RLS.
class Session {
  final String url;
  final String anonKey;
  final String token;
  final String uid;

  const Session(this.url, this.anonKey, this.token, this.uid);

  Map<String, String> get headers => {
        'apikey': anonKey,
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

  static final Map<String, Session?> _sessions = {};

  /// Null when the account is absent or the password is wrong — the caller
  /// skips rather than failing, so a missing login never looks like a bug.
  static Future<Session?> forRole(String role) async {
    if (_sessions.containsKey(role)) return _sessions[role];

    final env = TestEnv.load();
    final acct = env?.account(role);
    if (env == null || acct == null) return _sessions[role] = null;

    final res = await http.post(
      Uri.parse('${env.url}/auth/v1/token?grant_type=password'),
      headers: {'apikey': env.anonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': acct.email, 'password': acct.password}),
    );
    if (res.statusCode != 200) return _sessions[role] = null;

    final token = (jsonDecode(res.body) as Map)['access_token'] as String?;
    if (token == null) return _sessions[role] = null;

    // The uid is the JWT's `sub`. Decoded rather than queried — every RLS
    // check below is about what THIS uid may see, and asking the database who
    // we are would be asking the thing under test.
    final payload = token.split('.')[1];
    final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload)))) as Map;

    return _sessions[role] =
        Session(env.url, env.anonKey, token, claims['sub'] as String);
  }

  Future<http.Response> get(String query) =>
      http.get(Uri.parse('$url/rest/v1/$query'), headers: headers);

  Future<http.Response> post(String path, Object body,
          {bool returning = false}) =>
      http.post(
        Uri.parse('$url/rest/v1/$path'),
        headers: {
          ...headers,
          if (returning) 'Prefer': 'return=representation',
        },
        body: jsonEncode(body),
      );

  Future<http.Response> patch(String query, Object body) => http.patch(
        Uri.parse('$url/rest/v1/$query'),
        headers: headers,
        body: jsonEncode(body),
      );

  Future<http.Response> delete(String query) =>
      http.delete(Uri.parse('$url/rest/v1/$query'), headers: headers);

  /// Call an RPC and return its decoded body.
  Future<dynamic> rpc(String fn, [Map<String, dynamic> params = const {}]) async {
    final r = await post('rpc/$fn', params);
    if (r.statusCode >= 400) {
      throw StateError('rpc $fn -> ${r.statusCode} ${r.body}');
    }
    return r.body.isEmpty ? null : jsonDecode(r.body);
  }

  /// Rows from a select, or the error thrown so a test can assert on it.
  Future<List<Map<String, dynamic>>> rows(String query) async {
    final r = await get(query);
    if (r.statusCode >= 400) {
      throw StateError('select $query -> ${r.statusCode} ${r.body}');
    }
    return (jsonDecode(r.body) as List).cast<Map<String, dynamic>>();
  }
}
