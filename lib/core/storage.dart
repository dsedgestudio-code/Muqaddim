import 'dart:io' as io;
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// ⚠️ EVERY UPLOAD TAKES BYTES, NEVER A `dart:io` FILE. THIS IS WHY:
///
/// This app builds for the WEB as well as mobile, and on the web `dart:io` is
/// a stub. It COMPILES — which is the trap — and then throws the moment
/// anything reads it. `image_picker` on web returns a blob URL,
/// `File(picked.path)` cannot open it, and the upload fails with an error that
/// looks like a permissions or a network problem and is neither.
///
/// It took every file feature down at once on web — profile pictures, wall
/// images, book covers and book PDFs — one cause wearing four symptoms, and
/// none of them visible to `flutter analyze` or to a test suite that never
/// touches a file.
///
/// `XFile.readAsBytes()` behaves identically on every platform and
/// `uploadBinary` accepts the result. The filename travels separately because
/// it is only ever wanted for its extension: on web the "path" is a blob URL
/// and carries none, so callers pass `XFile.name`.

/// The two Supabase Storage buckets.
///
/// ⚠️ THESE IDS MUST MATCH THE DASHBOARD EXACTLY. A wrong id does not throw a
/// helpful error — the upload fails RLS, because the policies in
/// `99i_library.sql` are written against these names. `99i` §4 prints the real
/// bucket ids; if they differ, change them here and in that file together.
abstract final class Buckets {
  /// PUBLIC. Book covers, served straight to anyone who can see the catalogue.
  static const libraryBooks = 'library-books';

  /// PRIVATE. Yearly Rudad PDFs. Read is the Nazim plus whoever filed it.
  static const rudadReports = 'rudad-reports';

  /// PUBLIC. Profile pictures, shown wherever the person's name already is.
  /// Objects live at `<uid>/<random>.jpg` — the first path segment IS the
  /// owner, which is exactly what `99s` §3's write policy checks.
  static const avatars = 'avatars';

  /// PUBLIC. Images attached to wall posts. Same per-uploader folder shape as
  /// avatars — see `99t_wall.sql` §3.
  static const wallImages = 'wall-images';

  /// The monthly statement filed to the Nazim. PRIVATE, and read is limited
  /// to the Nazim and Finance by role — see 106 §1.
  static const financeReports = 'finance-reports';
}

/// Upload a book cover and return its public URL.
///
/// Named by book id, so replacing a cover overwrites rather than accumulating
/// orphans nobody will ever clean up. `upsert: true` is what makes that work.
Future<String> uploadBookCover({
  required String bookId,
  required Uint8List bytes,
  required String filename,
}) async {
  final path = '$bookId${_extensionOf(filename)}';

  await supabase.storage.from(Buckets.libraryBooks).uploadBinary(
        path,
        bytes,
        fileOptions: const FileOptions(upsert: true),
      );

  // A cache-buster: the path is stable by design, so without it a replaced
  // cover keeps showing the old image until the CDN entry expires.
  final url = supabase.storage.from(Buckets.libraryBooks).getPublicUrl(path);
  return '$url?v=${DateTime.now().millisecondsSinceEpoch}';
}

/// Upload a book's PDF and return its public URL.
///
/// ⚠️ THE NAME CARRIES A RANDOM SUFFIX, ON PURPOSE. The bucket is public, so
/// anyone holding a URL can read the file — which is the point, because a lent
/// PDF has to be openable without signing in. But a name of `<book_id>.pdf`
/// would let a stranger walk the catalogue's ids and pull down every book. The
/// suffix makes each object findable only if you were given the link.
///
/// It is NOT security: whoever you send it to can forward it. It stops the
/// library being scraped, which is the part that is actually avoidable.
///
/// [previousUrl] is deleted after a successful upload — because the suffix
/// changes each time, replacing a PDF would otherwise leave the old file
/// sitting there, still public, still reachable by its old link.
/// ⚠️ THE ONE UPLOAD THAT STILL STREAMS ON MOBILE, AND IT HAS TO.
///
/// Every other upload here takes bytes, because the web has no other option.
/// A book PDF is different in kind: images are capped at 1600px and land
/// around a few hundred KB, but a scanned book runs to tens of megabytes, and
/// the floor this app targets is **the cheapest Android on the market**.
/// Reading 40MB into a 1GB device to hand it straight back out is not a
/// slowdown, it is an out-of-memory kill.
///
/// So: [sourcePath] on mobile, where `file_picker` gives a real path and
/// `upload` streams from disk. [bytes] on web, where there is no path and no
/// choice. Exactly one of the two is used, decided by `kIsWeb` rather than by
/// which argument happens to be null — a device that somehow supplied both
/// should still take the cheap route.
Future<String> uploadBookPdf({
  required String bookId,
  Uint8List? bytes,
  String? sourcePath,
  String? previousUrl,
}) async {
  final path = '$bookId-${_randomSuffix()}.pdf';
  const opts = FileOptions(contentType: 'application/pdf');
  final store = supabase.storage.from(Buckets.libraryBooks);

  if (!kIsWeb && sourcePath != null) {
    await store.upload(path, io.File(sourcePath), fileOptions: opts);
  } else if (bytes != null) {
    await store.uploadBinary(path, bytes, fileOptions: opts);
  } else {
    throw ArgumentError(
        'uploadBookPdf needs a sourcePath on mobile or bytes on web');
  }

  // ⚠️ THE CLEANUP MUST NOT FAIL THE UPLOAD THAT ALREADY SUCCEEDED.
  //
  // This used to `await _deleteByUrl(previousUrl)` unguarded. If the delete was
  // refused — a different librarian uploaded the original, so RLS says no — the
  // whole function threw AFTER the new PDF had landed and BEFORE returning its
  // URL. The caller saw a failure, the book row kept pointing at the old file,
  // and the new object was orphaned in a public bucket.
  //
  // `deleteAvatar` guards exactly this case and explains why; this path did not.
  if (previousUrl != null) {
    try {
      await _deleteByUrl(previousUrl);
    } catch (_) {
      // An orphaned old PDF is housekeeping. Losing the new one is not.
    }
  }
  return supabase.storage.from(Buckets.libraryBooks).getPublicUrl(path);
}

/// Remove a book's PDF, given the URL stored on the row.
Future<void> deleteBookPdf(String? url) => _deleteByUrl(url);

Future<void> _deleteByUrl(String? url) =>
    _deleteFromBucket(Buckets.libraryBooks, url);

/// Delete the object a public URL points at.
///
/// ⚠️ THIS WAS WRITTEN TWICE, once for books and once for avatars, differing
/// only in the bucket name. The old book copy justified hardcoding the marker
/// as a string literal "so it can be const" — but interpolating a
/// `static const` IS const, so the duplication bought nothing and cost the
/// usual price: only one of the two copies was wrapped against a failed delete.
///
/// The public URL ends `/object/public/<bucket>/<path>`; the object key is
/// everything after the bucket name. Query strings are stripped first, because
/// covers append a cache-buster.
Future<void> _deleteFromBucket(String bucket, String? url) async {
  if (url == null || url.isEmpty) return;

  final clean = url.split('?').first;
  final marker = '/$bucket/';
  final at = clean.indexOf(marker);
  if (at < 0) return;

  final key = Uri.decodeComponent(clean.substring(at + marker.length));
  if (key.isEmpty) return;
  await supabase.storage.from(bucket).remove([key]);
}

/// Ten hex characters from the platform's secure generator.
///
/// `Random()` would not do: it is seeded from the clock, so two PDFs uploaded
/// in the same session would get adjacent suffixes and the whole point — that
/// a name cannot be guessed from another name — would be lost.
String _randomSuffix() {
  final r = Random.secure();
  return List.generate(5, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'))
      .join();
}

/// `.jpg` from `/some/dir/photo.JPG`, lower-cased, and `.jpg` when there is no
/// extension at all.
///
/// Hand-rolled rather than pulling in `package:path`, which is only a
/// transitive dependency here. Guards against a filename whose only dot is in
/// a directory name — `/my.photos/image` has no extension, and slicing at the
/// last dot would produce `.photos/image`.
String _extensionOf(String filePath) {
  final name = filePath.split(RegExp(r'[/\\]')).last;
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '.jpg';

  final ext = name.substring(dot).toLowerCase();
  // Only what the bucket is meant to hold, so an odd extension cannot become
  // an odd object key.
  const allowed = {'.jpg', '.jpeg', '.png', '.webp'};
  return allowed.contains(ext) ? ext : '.jpg';
}

/// Remove a book's cover. Safe to call when there is none.
Future<void> deleteBookCover(String bookId) async {
  // The extension is not knowable from the id alone, so every candidate is
  // named. Storage ignores paths that do not exist, which makes this a no-op
  // rather than an error for a book that never had a cover.
  await supabase.storage.from(Buckets.libraryBooks).remove([
    '$bookId.jpg',
    '$bookId.jpeg',
    '$bookId.png',
    '$bookId.webp',
  ]);
}

/// Store a yearly Rudad PDF and return its storage path.
///
/// ⚠️ THE PATH IS THE PERMISSION. `rudad_reports_read` compares the first
/// folder segment against `auth.uid()`, so the uid MUST lead — a report filed
/// under any other prefix becomes unreadable to the person who filed it, and
/// only the Nazim could ever open it again.
///
/// Returns the path, not a URL: the bucket is private, so a link has to be
/// signed at the moment someone asks for it.
Future<String> uploadRudadPdf({
  required String userId,
  required int year,
  required String reportType,
  required Uint8List bytes,
}) async {
  final path = '$userId/$year-$reportType.pdf';

  await supabase.storage.from(Buckets.rudadReports).uploadBinary(
        path,
        bytes,
        fileOptions: const FileOptions(
          upsert: true,
          contentType: 'application/pdf',
        ),
      );

  return path;
}

/// A time-limited link to a stored Rudad PDF.
///
/// One hour is long enough to open or forward the file and short enough that a
/// link pasted somewhere it should not be stops working on its own.
Future<String> signedRudadUrl(String path) =>
    supabase.storage.from(Buckets.rudadReports).createSignedUrl(path, 3600);

/// Upload a profile picture and return its public URL.
///
/// ⚠️ THE PATH IS `<uid>/<random>.jpg`, AND BOTH HALVES ARE LOAD-BEARING.
///
/// The FOLDER must be the uploader's own id, because that is literally what
/// `99s` §3 checks — `(storage.foldername(name))[1] = auth.uid()::text`. Put
/// the file anywhere else and the insert is refused by RLS, not by this code.
///
/// The RANDOM half is for the same reason book PDFs carry one: the bucket is
/// public, so a predictable `<uid>.jpg` would let anyone holding a user id
/// pull that person's photo straight out of storage without ever being allowed
/// to see them in the app. A member's face is not a secret, but it should not
/// be enumerable either.
///
/// [previousUrl] is deleted after a successful upload. Because the suffix
/// changes every time, replacing a photo would otherwise leave the old one
/// sitting in a public bucket, still reachable by its old link, forever.
Future<String> uploadAvatar({
  required String userId,
  required Uint8List bytes,
  required String filename,
  String? previousUrl,
}) async {
  final path = '$userId/${_randomSuffix()}${_extensionOf(filename)}';

  // Content type set explicitly rather than left to extension inference.
  // `_extensionOf` narrows an unrecognised extension to `.jpg`, so a PNG could
  // be stored as `.jpg` and then served as `image/jpeg` on the strength of a
  // name this file invented. Book PDFs and both report uploads all name their
  // type; avatars and wall images were the two that did not.
  await supabase.storage.from(Buckets.avatars).uploadBinary(path, bytes,
      fileOptions: FileOptions(contentType: _mimeFor(path)));
  final url = supabase.storage.from(Buckets.avatars).getPublicUrl(path);

  // AFTER the upload, never before: if the new one fails, the member still has
  // the old photo rather than having silently lost both.
  await deleteAvatar(previousUrl);
  return url;
}

/// Remove an avatar object, given the URL stored on the row.
Future<void> deleteAvatar(String? url) async {
  try {
    await _deleteFromBucket(Buckets.avatars, url);
  } catch (_) {
    // A failed cleanup must never fail the upload that already succeeded. The
    // member has their new picture; an orphaned old object is a housekeeping
    // problem, not something to show them an error about.
  }
}

/// Upload a wall-post image and return its public URL.
///
/// Same `<uid>/<random>` shape as avatars, for the same two reasons: `99t` §3's
/// write policy checks that the first path segment is the uploader, and a
/// public bucket with predictable names would let anyone walk the org's photos
/// without ever opening the app.
///
/// No `previousUrl` cleanup here, unlike avatars. A wall image belongs to a
/// POST, and posts are deleted through RLS by people who may not own the
/// object — an In-Charge moderating someone else's post cannot delete their
/// file. Orphaning the object is the safe direction: a moderation action must
/// never fail because a storage delete was refused.
Future<String> uploadWallImage({
  required String userId,
  required Uint8List bytes,
  required String filename,
}) async {
  final path = '$userId/${_randomSuffix()}${_extensionOf(filename)}';
  await supabase.storage.from(Buckets.wallImages).uploadBinary(path, bytes,
      fileOptions: FileOptions(contentType: _mimeFor(path)));
  return supabase.storage.from(Buckets.wallImages).getPublicUrl(path);
}

/// File a month's statement for the Nazim. `106` §1.
///
/// ⚠️ THE PATH IS NOT THE PERMISSION HERE, UNLIKE THE RUDAD BUCKET.
/// `rudad_reports_read` compares the leading folder against `auth.uid()`,
/// which suits a report belonging to whoever filed it. A monthly statement
/// belongs to the ORGANISATION, and the two people who may read it — the Nazim
/// and Finance — are identified by role, not by having filed it. So the path
/// is by period, which also means re-filing a corrected month overwrites the
/// old file instead of leaving two.
///
/// Returns the path, not a URL: the bucket is private, so a link has to be
/// signed at the moment somebody asks for it.
Future<String> uploadFinanceReport({
  required int year,
  required int month,
  required Uint8List bytes,
  required bool isPdf,
}) async {
  final mm = month.toString().padLeft(2, '0');
  final path = '$year/$year-$mm-statement.${isPdf ? 'pdf' : 'csv'}';

  await supabase.storage.from(Buckets.financeReports).uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          upsert: true,
          contentType: isPdf ? 'application/pdf' : 'text/csv',
        ),
      );

  return path;
}

/// A time-limited link to a filed statement.
///
/// Signed on demand rather than stored: a URL that never expires sitting in a
/// database column is the same thing as a public bucket with extra steps.
Future<String> signedFinanceReportUrl(String path) =>
    supabase.storage.from(Buckets.financeReports).createSignedUrl(path, 3600);

/// The image MIME type for a path this file produced.
///
/// `_extensionOf` narrows to a known set, so this only has to cover those four.
String _mimeFor(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.png')) return 'image/png';
  if (p.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}
