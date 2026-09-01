import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/book_download.dart';

/// Downloading is one rewritten URL, which means the whole feature is string
/// handling — and a wrong URL fails as "nothing happened", not as an error.
void main() {
  group('bookDownloadUri', () {
    const supabase =
        'https://ruaxogwiblcwownpfesa.supabase.co/storage/v1/object/public/library-books/abc.pdf';

    test('adds the parameter Supabase turns into an attachment', () {
      final u = bookDownloadUri(supabase, 'Riyad as-Salihin');
      expect(u.queryParameters['download'], 'Riyad as-Salihin.pdf');
      // The path must survive untouched, or it downloads a 404.
      expect(u.path, endsWith('/library-books/abc.pdf'));
    });

    test('keeps an existing query string instead of replacing it', () {
      final u = bookDownloadUri('$supabase?token=xyz', 'Book');
      expect(u.queryParameters['token'], 'xyz');
      expect(u.queryParameters['download'], 'Book.pdf');
    });

    test('leaves a URL that already asks for a download alone', () {
      final u = bookDownloadUri('$supabase?download=given.pdf', 'Other');
      expect(u.queryParameters['download'], 'given.pdf');
    });

    test('an external link is returned usable, not mangled', () {
      final u = bookDownloadUri('https://example.org/a/b.pdf', 'B');
      expect(u.host, 'example.org');
      expect(u.path, '/a/b.pdf');
    });
  });

  group('downloadFileName', () {
    test('always ends in .pdf, and never twice', () {
      expect(downloadFileName('Sahih al-Bukhari'), 'Sahih al-Bukhari.pdf');
      expect(downloadFileName('Notes.pdf'), 'Notes.pdf');
      expect(downloadFileName('NOTES.PDF'), 'NOTES.PDF');
    });

    test('strips characters a file system refuses', () {
      final n = downloadFileName('Tafsir: Vol/1 <draft>?');
      for (final bad in ['/', '\\', ':', '<', '>', '?', '*', '|', '"']) {
        expect(n.contains(bad), isFalse, reason: 'kept $bad');
      }
      expect(n, endsWith('.pdf'));
    });

    test('drops the trailing dot Windows would silently eat', () {
      expect(downloadFileName('Volume 1.'), 'Volume 1.pdf');
      expect(downloadFileName('Volume 1   '), 'Volume 1.pdf');
    });

    test('keeps Urdu, which is most of this catalogue', () {
      expect(downloadFileName('تفسیر ابن کثیر'), 'تفسیر ابن کثیر.pdf');
    });

    test('a very long title is cut short of the file system limit', () {
      final n = downloadFileName('The Sealed Nectar: Biography of the Noble '
          'Prophet, peace be upon him, in one very long volume indeed');
      expect(n.length, lessThanOrEqualTo(84));
      expect(n, endsWith('.pdf'));
    });

    test('a title made only of forbidden characters still names something', () {
      expect(downloadFileName('///'), 'book.pdf');
      expect(downloadFileName(''), 'book.pdf');
    });
  });
}
