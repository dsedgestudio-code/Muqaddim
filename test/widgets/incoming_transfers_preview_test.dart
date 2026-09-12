@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/incoming_transfers.dart';
import 'package:muqaddim/models/member_transfer.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/providers/transfers_provider.dart';

import '../support/preview_fonts.dart';

/// The incoming-transfer card, rendered so it can be looked at.
class _Me extends CurrentProfile {
  @override
  Future<Profile?> build() async => Profile(
        id: 'me',
        fullName: 'Me',
        halqaId: 'h1',
        role: 'roofka',
        isCircleIncharge: true,
        isBazmIncharge: false,
        isPocketIncharge: false,
        department: 'general',
        circleId: 'c-mine',
        createdAt: DateTime(2026, 1, 1),
      );
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('incoming transfer card', (tester) async {
    tester.view.physicalSize = const Size(1170, 1100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentProfileProvider.overrideWith(_Me.new),
        pendingTransfersProvider.overrideWith((ref) => [
              MemberTransfer(
                id: '1',
                profileId: 'p1',
                personName: 'محمد حسان افتخار',
                fromName: 'سرکل جامع',
                toName: 'سرکل مکی',
                toCircleId: 'c-mine',
                toPocketId: null,
                isPocket: false,
                initiatedBy: 'x',
                senderName: 'Farooq Zafar',
                status: 'pending',
                createdAt: DateTime.now(),
              ),
            ]),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(
          body: SingleChildScrollView(child: IncomingTransfers()),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/incoming_transfer.png'));
  });
}
