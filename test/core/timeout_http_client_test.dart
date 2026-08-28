import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:muqaddim/core/timeout_http_client.dart';

/// The deadline that stops a stalled request hanging forever.
///
/// The branch that matters is uploads-get-longer: get it backwards and either
/// every query waits 30s to fail, or a librarian's 40MB book upload is killed
/// at 15s and can never succeed on a slow connection.

/// A client that never answers, so the timeout is the only thing that can end
/// the request.
class _StalledClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      Completer<http.StreamedResponse>().future;
}

/// Answers at once, to prove a fast request is untouched.
class _InstantClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(Stream.value(utf8.encode('[]')), 200);
}

http.BaseRequest _req(String method, String url) =>
    http.Request(method, Uri.parse(url));

void main() {
  test('a stalled read gives up at 15s, not never', () {
    fakeAsync((async) {
      Object? thrown;
      TimeoutHttpClient(_StalledClient())
          .send(_req('GET', 'https://x.supabase.co/rest/v1/books'))
          // Recorded, not rethrown: an unhandled async error inside fakeAsync
          // fails the test before the assertions run.
          .catchError((Object e) {
        thrown = e;
        return http.StreamedResponse(const Stream.empty(), 499);
      });

      async.elapse(const Duration(seconds: 14));
      expect(thrown, isNull, reason: 'still waiting at 14s');

      async.elapse(const Duration(seconds: 2));
      expect(thrown, isA<http.ClientException>());
      // ErrorState.fromError keys off this word to show the offline message.
      expect('$thrown', contains('timeout'));
    });
  });

  test('a storage upload gets 30s, not 15', () {
    fakeAsync((async) {
      Object? thrown;
      TimeoutHttpClient(_StalledClient())
          .send(_req('POST', 'https://x.supabase.co/storage/v1/object/books/a.pdf'))
          // Recorded, not rethrown: an unhandled async error inside fakeAsync
          // fails the test before the assertions run.
          .catchError((Object e) {
        thrown = e;
        return http.StreamedResponse(const Stream.empty(), 499);
      });

      // A 40MB PDF on a slow connection is still legitimately in flight here.
      async.elapse(const Duration(seconds: 20));
      expect(thrown, isNull, reason: 'an upload must outlive the read deadline');

      async.elapse(const Duration(seconds: 11));
      expect(thrown, isA<http.ClientException>());
    });
  });

  test('reading FROM storage is a download, and gets the read deadline', () {
    // Only the write verbs are slow; a GET of a cover must not wait 30s.
    fakeAsync((async) {
      Object? thrown;
      TimeoutHttpClient(_StalledClient())
          .send(_req('GET', 'https://x.supabase.co/storage/v1/object/public/c.jpg'))
          // Recorded, not rethrown: an unhandled async error inside fakeAsync
          // fails the test before the assertions run.
          .catchError((Object e) {
        thrown = e;
        return http.StreamedResponse(const Stream.empty(), 499);
      });

      async.elapse(const Duration(seconds: 16));
      expect(thrown, isA<http.ClientException>());
    });
  });

  test('a request that answers is passed through untouched', () async {
    final res = await TimeoutHttpClient(_InstantClient())
        .send(_req('GET', 'https://x.supabase.co/rest/v1/books'));
    expect(res.statusCode, 200);
  });
}
