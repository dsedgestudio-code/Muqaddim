import 'dart:async';

import 'package:http/http.dart' as http;

/// The HTTP client Supabase runs on, with a deadline.
///
/// ⚠️ NOTHING IN THE APP HAD A TIMEOUT. `package:http`'s default is none, so a
/// connection that opens and then stalls — a captive portal, a dead cell
/// handover, a Supabase instance under load — leaves the future pending
/// forever. The user sees a spinner that never resolves and no error state,
/// because no error is ever thrown. Refreshing does not help; only killing the
/// app does.
///
/// Two deadlines, because one number cannot serve both: a query that has not
/// answered in 15 seconds is not going to, while a librarian uploading a 40MB
/// PDF over a slow connection legitimately needs longer.
class TimeoutHttpClient extends http.BaseClient {
  /// Everything that is not an upload.
  static const readTimeout = Duration(seconds: 15);

  /// Storage writes. A book PDF is the largest thing this app sends.
  static const uploadTimeout = Duration(seconds: 30);

  final http.Client _inner;

  TimeoutHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  /// Storage writes are the only long ones. A GET from `/storage/v1/` is a
  /// download and gets the read deadline like anything else.
  static bool _isUpload(http.BaseRequest request) =>
      request.url.path.contains('/storage/v1/') &&
      const {'POST', 'PUT', 'PATCH'}.contains(request.method);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final limit = _isUpload(request) ? uploadTimeout : readTimeout;
    return _inner.send(request).timeout(
      limit,
      onTimeout: () {
        // A ClientException is what `package:http` throws for other transport
        // failures, so every existing catch already handles this shape — and
        // ErrorState.fromError keys off the word "timeout".
        throw http.ClientException(
          'Request timeout after ${limit.inSeconds}s',
          request.url,
        );
      },
    );
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
