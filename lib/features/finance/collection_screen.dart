import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'aanat_tab.dart';
import 'collection_csv.dart';
import 'finance_dashboard.dart';
import 'fund_tab.dart';
import 'special_causes_tab.dart';
import 'zaati_aanat_tab.dart';

/// The Collection tab: the four ways money comes in.
///
/// Aanat and Zaati Aanat are RECURRING — the same people, every month — so
/// both are laid out as a roster you fill in, not a list you append to. Fund
/// and Special Causes are one-off gifts from whoever gives them, so both are
/// lists.
///
/// That difference is why the four sub-tabs do not share a layout: a roster
/// shows you who is MISSING, which an append-only list can never do, and
/// chasing the people who have not paid is the actual job.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen>
    with SingleTickerProviderStateMixin {
  /// Owned here rather than by `DefaultTabController` so the app bar's export
  /// button knows which tab it is exporting. A `DefaultTabController` would
  /// keep the index below the AppBar, where the action cannot reach it.
  late final TabController _tabs = TabController(length: 4, vsync: this)
    ..addListener(() {
      // Rebuild on tab change so the export tooltip and enabled state follow
      // the visible tab rather than lagging one behind it.
      if (!_tabs.indexIsChanging) setState(() {});
    });

  bool _exporting = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    return RoleShell(
      profile: profile,
      currentIndex: 1,
      onTabSelected: (i) => financeTab(context, i),
      appBar: AppHeader(
        title: 'Collection',
        actions: [
          // CLAUDE.md rule 4. The Finance spec names an export for each of
          // these four ledgers and none of them had one; the button belongs on
          // the screen that owns the tab bar rather than repeated inside all
          // four tab bodies.
          CsvExportButton(
            isLoading: _exporting,
            // Special Causes exports per cause from inside its own cards —
            // each cause is a separate ring-fenced ledger and a combined file
            // would merge money held for different people.
            hasData: _tabs.index != 3,
            onExport: _export,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Aanat'),
            Tab(text: 'Fund'),
            Tab(text: 'Zaati Aanat'),
            Tab(text: 'Special Causes'),
          ],
        ),
      ),
      body: Padding(
        // The bottom nav sits under this; without the inset the last row of
        // every tab hides behind it.
        //
        // ⚠️ spaceSmall (8pt) never did that — the capsule is navCapsuleHeight
        // (76pt) tall. The comment described the right fix and the number was
        // off by a factor of nine, so the last row stayed hidden anyway.
        padding: const EdgeInsets.only(bottom: navCapsuleHeight),
        child: TabBarView(
          controller: _tabs,
          children: const [
            AanatTab(),
            FundTab(),
            ZaatiAanatTab(),
            SpecialCausesTab(),
          ],
        ),
      ),
    );
  }

  Future<void> _export() async {
    final now = DateTime.now();
    setState(() => _exporting = true);
    try {
      final wrote = switch (_tabs.index) {
        0 => await CollectionCsv.aanat(ref, now.year, now.month),
        1 => await CollectionCsv.fund(ref, now.year, now.month),
        2 => await CollectionCsv.zaati(ref, now.year),
        _ => false,
      };
      if (!mounted || wrote) return;
      AppFeedback.showInfo(context, message: 'Nothing to export yet.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}
