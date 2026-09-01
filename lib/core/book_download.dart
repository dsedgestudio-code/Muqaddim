/// Turning a book's public URL into a download rather than a preview.
///
/// ── WHY THIS IS NINE LINES AND NOT A DOWNLOAD MANAGER ─────────────────────
///
/// The obvious build is: stream the file to disk with `http`, show a progress
/// bar, keep it in the documents directory, re-open it later. That is a real
/// amount of code, and on Android it does not even finish the job — handing a
/// saved file to another app needs a `content://` URI from a FileProvider,
/// which `url_launcher` cannot produce, so it would also mean a new
/// dependency to open the thing we just saved.
///
/// Supabase Storage already does it. A public object URL accepts a `download`
/// query parameter and answers with `Content-Disposition: attachment`, so the
/// browser or the OS saves the file instead of previewing it — using their own
/// download manager, with their own progress UI, into the folder the person
/// already knows to look in.
///
/// ⚠️ IT ALSO KEEPS THE ONE RULE THAT MATTERS ON A CHEAP ANDROID. The
/// download never passes through this app's memory. A scanned book runs to
/// tens of megabytes and the floor here is the cheapest phone on the market;
/// `readAsBytes` on one of those is an out-of-memory kill, not a slow moment.
/// The platform streams it and we never hold it.
library;

/// The URL that saves [url] to the device instead of opening it.
///
/// [title] becomes the saved file's name, so somebody's Downloads folder says
/// "Riyad as-Salihin.pdf" rather than a uuid — the object is named after the
/// book id, which is right for storage and useless to a reader.
///
/// Any URL is returned intact if it already carries a `download` parameter,
/// and the separator respects an existing query string. A non-Supabase link
/// simply ignores the parameter, which is the correct outcome: an external
/// book is somebody else's file and this app should not pretend to control
/// how it is served.
Uri bookDownloadUri(String url, String title) {
  final base = Uri.parse(url);
  if (base.queryParameters.containsKey('download')) return base;

  return base.replace(queryParameters: {
    ...base.queryParameters,
    'download': downloadFileName(title),
  });
}

/// A file name a person can read, that a file system will accept.
///
/// Windows is the strictest of the platforms this could land on, so its
/// forbidden set is the one used — a name that works there works everywhere.
/// Trailing dots and spaces go too: Windows silently strips them, which turns
/// "Vol. 1." into a name that no longer matches what was asked for.
String downloadFileName(String title) {
  var name = title
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'[. ]+$'), '');

  // Long titles are real here — "The Sealed Nectar: Biography of the Noble
  // Prophet, peace be upon him" is 66 characters before the extension. Most
  // file systems stop at 255 bytes, and a multi-byte Urdu title reaches that
  // in far fewer characters than it looks, so this cuts well short of it.
  if (name.length > 80) name = name.substring(0, 80).trim();

  // A title made entirely of characters the file system refuses would leave
  // nothing at all, and an empty name is worse than a dull one.
  if (name.isEmpty) name = 'book';

  return name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf';
}
