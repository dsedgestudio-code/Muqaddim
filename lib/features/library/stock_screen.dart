import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/library_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// What the library actually holds — BUILD_18 item 38.
///
/// ⚠️ "Available Stock" WAS A NUMBER THAT LED NOWHERE. The dashboard card
/// showed a total with no tap target, so the one figure a librarian is asked
/// about — what is on the shelf right now — could be read and never opened.
/// A count you cannot break down is a count you have to trust blindly.
///
/// Derived entirely from `books_availability`, which the catalogue already
/// loads: this screen adds no query and works offline off the same cache.
class StockScreen extends ConsumerWidget {
  const StockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksAsync = ref.watch(booksNotifierProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Stock',
        subtitle: 'Everything the library holds',
      ),
      body: booksAsync.when(
        loading: () => const ShimmerList(itemHeight: 72),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(booksNotifierProvider)),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.books,
              title: 'Nothing catalogued yet',
              subtitle: 'Books added to the catalogue are counted here.',
            );
          }

          final pdfs = all.where((b) => b.isPdf).toList();
          final shelf = all.where((b) => b.isPhysical).toList()
            // On the shelf, what is scarce comes first: a librarian opening
            // this is usually looking for what has run out, not for what is
            // sitting there.
            ..sort((a, b) => a.copiesAvailable.compareTo(b.copiesAvailable));

          final copies =
              shelf.fold<int>(0, (sum, b) => sum + b.totalCopies);
          final available =
              shelf.fold<int>(0, (sum, b) => sum + b.copiesAvailable);

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              _Totals(
                titles: all.length,
                pdfs: pdfs.length,
                copies: copies,
                available: available,
              ),

              SectionHeader(title: 'On the shelf  ·  ${shelf.length}'),
              if (shelf.isEmpty)
                const _Note('No physical books catalogued.')
              else
                for (final b in shelf)
                  AppCard(
                    title: b.title,
                    subtitle: b.author ?? 'Unknown author',
                    leading: Icon(Icons.menu_book_outlined,
                        color: context.accent),
                    trailingText:
                        '${b.copiesAvailable} of ${b.totalCopies}',
                    // Red only when every copy is out — a book with one of
                    // three left is not a problem, and colouring it as one
                    // teaches the librarian to ignore the colour.
                    accentStripeColor:
                        b.copiesAvailable == 0 ? colorRed : null,
                  ),

              SectionHeader(title: 'PDFs  ·  ${pdfs.length}'),
              if (pdfs.isEmpty)
                const _Note('No PDFs uploaded.')
              else
                for (final b in pdfs)
                  AppCard(
                    title: b.title,
                    subtitle: b.author ?? 'Unknown author',
                    leading: Icon(Icons.picture_as_pdf_outlined,
                        color: context.accent),
                    // A PDF with no file is the one stock problem invisible
                    // from a count: it is catalogued, it reads as available,
                    // and nobody can open it.
                    trailingText:
                        b.isPdfWithoutFile ? 'No file' : 'Unlimited',
                    accentStripeColor:
                        b.isPdfWithoutFile ? colorWarning : null,
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  final int titles;
  final int pdfs;
  final int copies;
  final int available;

  const _Totals({
    required this.titles,
    required this.pdfs,
    required this.copies,
    required this.available,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(
            spaceScreen, spaceStandard, spaceScreen, 0),
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          gradient: context.headerGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: context.shadowCard,
        ),
        child: Row(
          children: [
            _Figure(value: '$titles', label: 'Titles'),
            _Figure(value: '$copies', label: 'Copies'),
            _Figure(value: '$available', label: 'On shelf'),
            _Figure(value: '$pdfs', label: 'PDFs'),
          ],
        ),
      );
}

class _Figure extends StatelessWidget {
  final String value;
  final String label;

  const _Figure({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            // ⚠️ EXPLICIT WHITE. `AppTextStyles.headlineLarge` carries no
            // colour of its own any more, so it would inherit the page's
            // onSurface — which on this gradient band is the same navy the
            // band is painted in.
            Text(value,
                style: AppTextStyles.headlineLarge
                    .copyWith(color: context.onHeader)),
            Text(label,
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.accentSoft)),
          ],
        ),
      );
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, 0, spaceScreen, spaceStandard),
        child: Text(text,
            style: AppTextStyles.bodyMedium
                .copyWith(color: context.textSecondary)),
      );
}
