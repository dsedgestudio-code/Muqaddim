import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/incoming_transfers.dart';
import 'package:muqaddim/models/member_transfer.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/providers/transfers_provider.dart';

/// Only the transfers coming TO you are actionable.
///
/// ⚠️ `my_member_transfers()` RETURNS BOTH DIRECTIONS. The sender is a party to
/// his own proposal and must see it — but he cannot answer it, the other
/// In-Charge does. Showing both would put an Accept button on a row where it
/// does nothing, which is the dead-affordance defect this project keeps
/// finding.
Profile _ic({required String circleId}) => Profile(
      id: 'me',
      fullName: 'Me',
      halqaId: 'h1',
      role: 'roofka',
      isCircleIncharge: true,
      isBazmIncharge: false,
      isPocketIncharge: false,
      department: 'general',
      circleId: circleId,
      createdAt: DateTime(2026, 1, 1),
    );

MemberTransfer _t({
  required String id,
  required String toCircle,
  String person = 'Somebody',
}) =>
    MemberTransfer(
      id: id,
      profileId: 'p-$id',
      personName: person,
      fromName: 'Circle A',
      toName: 'Circle B',
      toCircleId: toCircle,
      toPocketId: null,
      isPocket: false,
      initiatedBy: 'other-ic',
      senderName: 'Farooq Zafar',
      status: 'pending',
      createdAt: DateTime.now(),
    );

class _Fixed extends TransferActions {
  @override
  void build() {}
}

Future<void> _pump(
  WidgetTester tester,
  List<MemberTransfer> transfers, {
  String myCircle = 'c-mine',
}) async {
  tester.view.physicalSize = const Size(1170, 1600);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      pendingTransfersProvider.overrideWith((ref) => transfers),
      currentProfileProvider.overrideWith(() => _Me(_ic(circleId: myCircle))),
      transferActionsProvider.overrideWith(_Fixed.new),
    ],
    child: MaterialApp(
      theme: buildAppTheme(),
      home: const Scaffold(body: SingleChildScrollView(child: IncomingTransfers())),
    ),
  ));
  await tester.pumpAndSettle();
}

class _Me extends CurrentProfile {
  final Profile p;
  _Me(this.p);
  @override
  Future<Profile?> build() async => p;
}

void main() {
  testWidgets('a transfer coming to my circle is shown with both actions',
      (tester) async {
    await _pump(tester, [_t(id: '1', toCircle: 'c-mine', person: 'Zaid')]);

    expect(find.text('Zaid'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    // ⚠️ WHO SENT IT IS THE ACTIONABLE PART — patch 190 stores the name on the
    // row precisely because the join could not supply it.
    expect(find.textContaining('Farooq Zafar'), findsOneWidget);
  });

  testWidgets('a transfer I SENT is not actionable here', (tester) async {
    await _pump(tester, [_t(id: '2', toCircle: 'somebody-elses-circle')]);

    expect(find.text('Accept'), findsNothing);
    expect(find.text('Decline'), findsNothing);
  });

  testWidgets('nothing at all when nothing is incoming', (tester) async {
    await _pump(tester, const []);
    // It sits inside other screens, so an empty-state card would be a
    // permanent block of text about a thing that almost never happens.
    expect(find.byType(Card), findsNothing);
    expect(find.textContaining('Being sent'), findsNothing);
  });
}
