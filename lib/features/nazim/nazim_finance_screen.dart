import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/money.dart';
import '../../providers/expense_admin_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';
import '../finance/aanat_tab.dart';
import '../finance/fund_tab.dart';
import '../finance/special_causes_tab.dart';
import '../finance/zaati_aanat_tab.dart';

/// The Nazim's Finance overlay — BUILD_06, "View all Finance data (read-only)".
///
/// ⚠️ THIS WAS A PLACEHOLDER. `/nazim/finance` rendered `RolePlaceholderScreen`,
/// so the Nazim — who by rule is full admin — could see none of the books.
///
/// It REUSES the Finance department's own tabs with `readOnly: true` rather
/// than duplicating them. Two copies of a collection grid is two places for the
/// totals to disagree, and the Nazim is the person who would notice.
///
/// Read-only is about the COLLECTION side only, which is what BUILD_06 asks
/// for: Finance keeps the books, the Nazim reads them. Expenses stay editable
/// and live on their own screen — RLS (`exp_update_scoped`) already lets the
/// Nazim fix what Finance missed.
///
/// No bottom nav: this is a drill-down from the Nazim's More tab, like the
/// circle and pocket detail screens, so it keeps a back button instead.
class NazimFinanceScreen extends ConsumerWidget {
  const NazimFinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carry = ref.watch(carryForwardProvider).valueOrNull;
    final flagged =
        ref.watch(flaggedExpensesProvider).valueOrNull ?? const [];

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: const AppHeader(
          title: 'Finance',
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Aanat'),
              Tab(text: 'Fund'),
              Tab(text: 'Zaati Aanat'),
              Tab(text: 'Special Causes'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceMedium, spaceScreen, 0),
              child: AppCard(
                title: pkr(carry?.currentBalance),
                subtitle: 'Current balance  ·  '
                    'in ${pkr(carry?.inflowToDate)}  ·  '
                    'out ${pkr(carry?.outflowToDate)}',
                leading: const Icon(Icons.account_balance_wallet_outlined,
                    color: colorPrimary),
                trailing: const Icon(Icons.chevron_right,
                    color: colorTextSecondary),
                // ⚠️ CHARTS, NOT EXPENSES. This card states a balance and
                // the inflow and outflow behind it, and it used to open the
                // EXPENSES list — the outflow half of the two figures it
                // just showed. Owner, 2026-09-06: the Nazim wants "the
                // proper view on all the finance" here, and the year drawn
                // is the only screen that answers the question this card
                // raises: is the shape of the year good or bad.
                onTap: () => context.push('${Routes.nazim}/finance/charts'),
              ),
            ),

            // ⚠️ EXPENSES KEEPS ITS OWN WAY IN. The balance card above was
            // the ONLY route a Nazim had to the expenses list, so
            // repointing it would have closed one dead end by opening
            // another — and `flagged_expenses_screen` only ever pushes to a
            // single expense by id, never to the list.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceSmall, spaceScreen, 0),
              child: AppCard(
                title: 'All expenses',
                subtitle: 'Every entry, and the ones you can still correct.',
                leading: const Icon(Icons.receipt_long_outlined,
                    color: colorPrimary),
                trailing: const Icon(Icons.chevron_right,
                    color: colorTextSecondary),
                onTap: () =>
                    context.push('${Routes.nazim}/finance/expenses'),
              ),
            ),

            // BUILD_18 item 36 — the read side of "Flag for the Nazim". The
            // row appears only when something is actually flagged: a permanent
            // "0 flagged" tile on the one screen the Nazim reads most would be
            // furniture within a week.
            if (flagged.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceScreen, spaceSmall, spaceScreen, 0),
                child: AppCard(
                  title: 'Flagged for you  ·  ${flagged.length}',
                  subtitle: 'Finance is waiting on a decision.',
                  isAlert: true,
                  accentStripeColor: colorRed,
                  leading: const Icon(Icons.flag_rounded, color: colorRed),
                  onTap: () => context.push('${Routes.nazim}/finance/flagged'),
                ),
              ),

            const SectionHeader(title: 'Collection  ·  read-only'),
            const Expanded(
              child: TabBarView(
                children: [
                  AanatTab(readOnly: true),
                  FundTab(readOnly: true),
                  ZaatiAanatTab(readOnly: true),
                  SpecialCausesTab(readOnly: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
