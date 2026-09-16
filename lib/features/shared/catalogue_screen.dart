import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/book_download.dart';
import '../../core/app_feedback.dart';
import '../../core/search_query.dart';
import '../../models/book.dart';
import '../../providers/book_request_provider.dart';
import '../../providers/library_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/section_header.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// The library, as everybody else sees it.
///
/// ── WHY THIS SCREEN EXISTS ────────────────────────────────────────────────
///
/// The library had exactly one reader: its own In-Charge. `books_access` was
/// `FOR ALL USING (is_library_roofka() OR is_nazim())` — the only policy on
/// the table — so every member on every screen read zero books, and
/// `books_availability` inherited that through `security_invoker` despite
/// being granted to everyone. `103` opens it; this is what opens onto.
///
/// ── ONE SEARCH, AND NO QUESTION BEFORE IT ─────────────────────────────────
///
/// The first sketch asked "physical book or PDF?" before the search box. That
/// makes someone answer a question before they have said what they want, to
/// save a filter they may not care about. So: one field, both formats, and the
/// difference lives in the ACTION on the card — read it now, or come and
/// collect it.
///
/// ── A PHYSICAL BOOK IS SHOWN TO PEOPLE WHO CANNOT BORROW IT ───────────────
///
/// Deliberate. Borrowing needs a membership, because a physical copy has to
/// come back; seeing does not. Hiding the shelf from a guest would make the
/// library look emptier than it is, and the honest line — held here, members
/// can borrow it — is a better reason to join than any banner asking them to.
class CatalogueScreen extends ConsumerStatefulWidget {
  /// False for a guest or someone still waiting. Controls what the card
  /// OFFERS, never what it SHOWS.
  final bool canBorrow;

  const CatalogueScreen({this.canBorrow = false, super.key});

  @override
  ConsumerState<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends ConsumerState<CatalogueScreen> {
  SearchQuery _query = SearchQuery.empty;

  /// null = everything. The chip is for people who already know which they
  /// want; it is never a gate in front of the search.
  bool? _pdfOnly;

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(booksNotifierProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: 'Library',
        subtitle: 'Open to everyone',
        bottom: HeaderSearchField(
          hint: 'Search by title or author',
          onChanged: (v) => setState(() => _query = SearchQuery(v)),
        ),
        bottomHeight: HeaderSearchField.height,
      ),
      body: booksAsync.when(
        loading: () => const ShimmerList(itemHeight: 88),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(booksNotifierProvider)),
        data: (all) {
          final rows = all
              .where((b) => switch (_pdfOnly) {
                    true => b.isPdf,
                    false => b.isPhysical,
                    null => true,
                  })
              .where((b) => _query.matches([b.title, b.author ?? '']))
              .toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FormatChips(
                value: _pdfOnly,
                onChanged: (v) => setState(() => _pdfOnly = v),
              ),
              Expanded(
                child: rows.isEmpty
                    ? _empty(all.isEmpty)
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: spaceXL),
                        itemCount: rows.length + 1,
                        itemBuilder: (_, i) {
                          if (i == 0) {
                            return SectionHeader(
                              tight: true,
                              title: '${rows.length} book'
                                  '${rows.length == 1 ? '' : 's'}',
                            );
                          }
                          return _BookRow(
                            book: rows[i - 1],
                            canBorrow: widget.canBorrow,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(bool catalogueIsEmpty) => EmptyState(
        illustration: EmptyStateArt.books,
        // Two genuinely different states. An empty shelf is not the reader's
        // fault and must not be worded as a failed search — this library
        // launches nearly empty, and the first person through the door should
        // not think they typed something wrong.
        title: catalogueIsEmpty ? 'The library is just starting' : 'Nothing found',
        subtitle: catalogueIsEmpty
            ? 'Books will appear here as they are added.'
            : 'Try fewer words, or a different spelling of the title.',
      );
}

/// Everything · PDFs · On the shelf.
///
/// A filter, not a fork: "Everything" is selected by default and is a real
/// choice you can come back to, rather than a question answered once before
/// the search and then forgotten.
class _FormatChips extends StatelessWidget {
  final bool? value;
  final ValueChanged<bool?> onChanged;

  const _FormatChips({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool? v) {
      final selected = value == v;
      return Padding(
        padding: const EdgeInsets.only(right: spaceSmall),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) {
            AppFeedback.tap();
            onChanged(v);
          },
        ),
      );
    }

    // ⚠️ SCROLLS. Three chips in a plain Row overflow a 320dp screen at 1.6
    // text scale — "On the shelf" is the one that goes over the edge, and it
    // is the label that cannot be shortened without lying about what it means.
    // `MonthChips` solved the same problem the same way.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, spaceMicro),
      child: Row(children: [
        chip('Everything', null),
        chip('PDFs', true),
        chip('On the shelf', false),
      ]),
    );
  }
}

class _BookRow extends StatelessWidget {
  final Book book;
  final bool canBorrow;

  const _BookRow({required this.book, required this.canBorrow});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: book.title,
      // ⚠️ TWO LINES, AND THE PREVIEW IS WHY. At one line the shelf read
      // "The Sealed Ne…", "Fortress of the …", "ACCA F3 — Fin…" — a column of
      // books you cannot tell apart, which is the one thing a catalogue may
      // not do. A truncated title is not a shorter title; it is a different
      // book to whoever is scanning.
      titleMaxLines: 2,
      // ⚠️ STANDING FIRST, AND NO "PDF". Two more things the preview showed.
      //
      // Author-then-standing pushed "All 2 copies out" off the end of the
      // second line — the app cut the one fact that decides whether it is
      // worth walking to the library, and kept the one anybody could guess.
      // What is scarce goes first; the author survives the truncation because
      // it is what you already knew when you searched.
      //
      // And the word "PDF" sat beside a PDF icon, next to an open-in-new
      // icon, on a row filtered by a chip that says PDFs. Four ways of saying
      // it, one of them spending a line of a phone screen.
      subtitle: [
        if (_standing != null) _standing!,
        if (book.author != null && book.author!.isNotEmpty) book.author!,
      ].join('  ·  '),
      leading: IconMedallion(
        icon: book.isPdf
            ? Icons.picture_as_pdf_outlined
            : Icons.menu_book_outlined,
      ),
      trailing: _action(context),
      // ⚠️ BUILD_18 items 13 and 42 — THIS WAS `null` FOR EVERY PHYSICAL BOOK.
      // The shelf half of the catalogue was a list you could read and not
      // touch: a guest tapped a book and nothing happened at all, and a member
      // got an info box telling them to go and ask somebody. Now a PDF opens
      // itself, as it always did, and a physical book opens the one screen
      // that can do something about it.
      onTap: book.isPdf ? () => _open(context) : () => _openSheet(context),
    );
  }

  void _openSheet(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        // Above the floating nav capsule — see rootnav note in CHANGELOG.
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => _BookSheet(book: book, canBorrow: canBorrow),
      );

  /// What is true about this book, said the same way to everyone.
  ///
  /// Null when there is nothing worth a line: a readable PDF is already marked
  /// by its medallion and its action.
  String? get _standing {
    if (book.isPdf) {
      return book.isPdfWithoutFile ? 'File not uploaded yet' : null;
    }
    // A member sees the live count, because it decides whether it is worth
    // walking over. Anyone else sees where it is, because the count is not
    // their decision to make.
    return canBorrow ? book.availabilityLabel : 'Held at the library';
  }

  /// ⚠️ AN ICON, NOT A WORD. "Read" and "Borrow" cost about ninety logical
  /// pixels of a phone's width, and on this row that width comes straight out
  /// of the title — the preview showed the buttons legible and the books
  /// unidentifiable, which is the wrong way round. The card is tappable, the
  /// action is named in its tooltip, and the title got the space back.
  Widget? _action(BuildContext context) {
    if (book.isPdf) {
      if (book.isPdfWithoutFile) return null;
      // Two actions, no menu: the ROW reads it where it is, the BUTTON keeps
      // it. Reading is the common case and gets the bigger target; keeping is
      // the deliberate one and gets the explicit icon.
      return IconButton(
        icon: const Icon(Icons.download_rounded, size: 20),
        tooltip: 'Download',
        color: context.accent,
        onPressed: () => _download(context),
      );
    }
    // ⚠️ NO TRAILING BUTTON ON A PHYSICAL BOOK ANY MORE. It used to open an
    // info box saying "ask the Library In-Charge" — a button whose entire
    // function was to tell you it could not help. The row itself now opens the
    // sheet, where asking is something the app does rather than something it
    // instructs you to go and do in person.
    return null;
  }

  /// Read it where it is.
  Future<void> _open(BuildContext context) => _launch(context, keep: false);

  /// Keep it. The platform's own download manager does the work — see
  /// `book_download.dart` for why that is the whole implementation.
  Future<void> _download(BuildContext context) => _launch(context, keep: true);

  Future<void> _launch(BuildContext context, {required bool keep}) async {
    final url = book.pdfUrl;
    if (url == null || url.isEmpty) return;
    AppFeedback.tap();

    // ⚠️ EXTERNAL, NOT IN-APP, AND NOT INTO MEMORY. A scanned book runs to
    // tens of megabytes and the floor here is the cheapest Android on the
    // market — pulling one into RAM is an out-of-memory kill rather than a
    // slow moment. The platform streams it, whether it is previewing or
    // saving, and this app never holds a byte of it.
    final target =
        keep ? bookDownloadUri(url, book.title) : Uri.parse(url);

    final ok =
        await launchUrl(target, mode: LaunchMode.externalApplication);
    if (!context.mounted) return;

    if (!ok) {
      AppFeedback.showError(context,
          message: 'Nothing on this device can open that file.');
      return;
    }
    if (keep) {
      // Said plainly, because the download happens in another app's UI and
      // this screen otherwise looks like nothing happened at all.
      AppFeedback.showSuccess(context,
          message: 'Saving ${downloadFileName(book.title)} to your downloads.');
    }
  }
}

/// One physical book, and the one thing a reader can do about it: ask.
///
/// ⚠️ ASKING IS NOT BORROWING, AND THE COPY IS NOT RESERVED. A request records
/// an intention; the Library In-Charge still hands over a copy and enters the
/// loan. `112_a_reader_may_ask.sql` keeps the two tables apart for exactly this
/// reason — if a request moved the availability count, "I might like this"
/// would take the book off the shelf for everybody else.
///
/// A GUEST MAY ASK TOO. `103` opened the catalogue to guests because a book is
/// not a privilege of membership; a catalogue you may read and never ask from
/// would only move the gate one step later. What a guest cannot do is walk off
/// with a copy, and the In-Charge answering the request is where that is
/// decided — by a person, not by a hidden button.
class _BookSheet extends ConsumerWidget {
  final Book book;
  final bool canBorrow;

  const _BookSheet({required this.book, required this.canBorrow});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myBookRequestsProvider).valueOrNull ?? const [];
    // Newest first from the provider, so the first match is the current state
    // of this reader's asking. A withdrawn one is skipped: changing your mind
    // should leave the book offerable again rather than showing you a record
    // of having changed it.
    final last = mine
        .where((r) => r.bookId == book.id && r.status != 'withdrawn')
        .firstOrNull;
    final open = last != null && last.isPending ? last : null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(spaceScreen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(book.title, style: AppTextStyles.headlineMedium),
            if (book.author != null && book.author!.isNotEmpty) ...[
              const SizedBox(height: spaceSmall),
              Text(book.author!,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textSecondary)),
            ],
            const SizedBox(height: spaceStandard),

            // The count, said the same way here as on the row it opened from.
            Text(
              canBorrow
                  ? book.availabilityLabel
                  : 'Held at the library',
              style: AppTextStyles.bodyLarge,
            ),

            if (book.description != null && book.description!.isNotEmpty) ...[
              const SizedBox(height: spaceStandard),
              Text(book.description!, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
            ],

            const SizedBox(height: spaceLarge),

            if (open != null)
              // ⚠️ WITHDRAW, NOT A SECOND ASK. The partial unique index refuses
              // a second open request, so an "Ask again" button would fail at
              // the database and look like the app being broken. What is
              // actually available here is changing your mind.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'You asked for this one. The Library In-Charge will '
                      'answer.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: context.textSecondary),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(bookRequestActionsProvider.notifier)
                          .withdraw(open.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('Withdraw'),
                  ),
                ],
              )
            else ...[
              // ⚠️ THE READER IS TOLD THE OUTCOME HERE OR NOWHERE. They cannot
              // see `book_loans` and there is no notification for this — if
              // the answer did not surface on the book they asked about, an
              // answered request would look exactly like an ignored one.
              if (last != null) ...[
                Text(
                  last.status == 'issued'
                      ? 'Set aside for you. Collect it from the library.'
                      : 'Not available at the moment. You can ask again.',
                  style: AppTextStyles.bodyMedium.copyWith(
                      color: last.status == 'issued'
                          ? colorSuccess
                          : context.textSecondary),
                ),
                const SizedBox(height: spaceStandard),
              ],
              PrimaryButton(
                label: last == null ? 'Request this book' : 'Ask again',
                onPressed: () => _request(context, ref),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _request(BuildContext context, WidgetRef ref) async {
    AppFeedback.tap();
    try {
      await ref.read(bookRequestActionsProvider.notifier).request(book.id);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      AppFeedback.showInfo(context,
          message: 'Asked for. The Library In-Charge sees it now.');
    } catch (_) {
      if (!context.mounted) return;
      AppFeedback.showError(context,
          message: 'Could not send that just now. Try again in a moment.');
    }
  }
}
