import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/features/soficlef/shipment_page.dart';
import 'package:islah/features/soficlef/shipments_page.dart';
import 'package:islah/l10n/app_localizations.dart';

Map<String, dynamic> _shipment(
  String bon,
  DateTime date,
  List<String> ids,
  int back, {
  bool closed = false,
}) => {
  'date': Timestamp.fromDate(date),
  'agent': {
    'id': 'a1',
    'firstName': 'Samir',
    'lastName': 'Haddad',
    'phone': '0661000000',
  },
  'lines': [
    {'ref': 'HG-100', 'qty': 2, 'ticketIds': ids.take(2).toList()},
    {'ref': 'ZX-9', 'qty': ids.length - 2, 'ticketIds': ids.skip(2).toList()},
  ],
  'ticketIds': ids,
  'returnedCount': back,
  'status': closed ? 'closed' : 'open',
  'createdAt': Timestamp.fromDate(date),
  'createdBy': 'u1',
};

Map<String, dynamic> _ticket(
  String id,
  String ref,
  String status,
  String bon, {
  bool returned = false,
}) => {
  'number': 'R26-0001-$id',
  'receptionId': 'r1',
  'receptionNumber': 'R26-0001',
  'index': 1,
  'status': status,
  'missing': false,
  'customer': {'id': 'c1', 'name': 'Karim B.', 'phone': '0558471266'},
  'productRef': ref,
  'receivedAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
  'cycles': [
    {
      'n': 1,
      'bonNumber': bon,
      'sentAt': Timestamp.fromDate(DateTime(2026, 2, 1)),
      if (returned) 'returnedAt': Timestamp.fromDate(DateTime(2026, 2, 10)),
    },
  ],
};

Future<FakeFirebaseFirestore> _seed() async {
  final db = FakeFirebaseFirestore();
  await db
      .collection('shipments')
      .doc('100')
      .set(_shipment('100', DateTime(2026, 2, 1), ['t1', 't2', 't3', 't4'], 1));
  await db
      .collection('shipments')
      .doc('200')
      .set(
        _shipment(
          '200',
          DateTime(2026, 3, 1),
          ['t5', 't6', 't7'],
          3,
          closed: true,
        ),
      );
  await db
      .collection('tickets')
      .doc('t1')
      .set(_ticket('1', 'HG-100', 'ready', '100', returned: true));
  await db
      .collection('tickets')
      .doc('t2')
      .set(_ticket('2', 'HG-100', 'at_soficlef', '100'));
  await db
      .collection('tickets')
      .doc('t3')
      .set(_ticket('3', 'ZX-9', 'at_soficlef', '100'));
  await db
      .collection('tickets')
      .doc('t4')
      .set(_ticket('4', 'ZX-9', 'at_soficlef', '100'));
  return db;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  Widget home, {
  Locale locale = const Locale('ar'),
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => home),
      GoRoute(
        path: '/shipment/:bon',
        builder: (_, s) => ShipmentPage(bonNumber: s.pathParameters['bon']!),
      ),
      GoRoute(
        path: '/return',
        builder: (_, s) =>
            Scaffold(body: Text('return ${s.uri.queryParameters['bon']}')),
      ),
      GoRoute(
        path: '/ticket/:id',
        builder: (_, s) =>
            Scaffold(body: Text('ticket ${s.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [firestoreProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        routerConfig: router,
        locale: locale,
        theme: AppTheme.light(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('archive: newest first, progress and complete mark', (
    tester,
  ) async {
    await _pump(tester, await _seed(), const ShipmentsPage());
    expect(find.text('عاد 1 من 4'), findsOneWidget);
    expect(find.text('عاد 3 من 3'), findsOneWidget);
    expect(find.byKey(const Key('shipment-closed-mark')), findsOneWidget);
    final p = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('shipment-progress-100')),
    );
    expect(p.value, 0.25);
    // newest first: bon 200 (March) above bon 100 (February)
    expect(
      tester.getTopLeft(find.byKey(const Key('shipment-200'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('shipment-100'))).dy),
    );
  });

  testWidgets('archive: Arabic is RTL, bon number and date are LTR', (
    tester,
  ) async {
    await _pump(tester, await _seed(), const ShipmentsPage());
    expect(
      Directionality.of(tester.element(find.byType(ShipmentsPage))),
      TextDirection.rtl,
    );
    final bon = find.text('N° 100');
    expect(Directionality.of(tester.element(bon)), TextDirection.ltr);
    final date = find.text('01/02/2026');
    expect(Directionality.of(tester.element(date)), TextDirection.ltr);
  });

  testWidgets(
    'archive: tap opens the detail with the return button for an open bon',
    (tester) async {
      await _pump(tester, await _seed(), const ShipmentsPage());
      await tester.tap(find.byKey(const Key('shipment-100')));
      await tester.pumpAndSettle();
      expect(find.byType(ShipmentPage), findsOneWidget);
      // returned per reference: HG-100 -> 1, ZX-9 -> 0, total 1 of 04
      expect(find.text('04'), findsOneWidget);
      expect(find.byKey(const Key('shipment-call')), findsOneWidget);
      expect(find.byKey(const Key('ship-ticket-t1')), findsOneWidget);
      expect(find.text('جاهز'), findsOneWidget); // t1 current status
      await tester.tap(find.byKey(const Key('shipment-return')));
      await tester.pumpAndSettle();
      expect(find.text('return 100'), findsOneWidget);
    },
  );

  testWidgets(
    'detail: a closed bon has no return button; ticket tap opens the ticket',
    (tester) async {
      final db = await _seed();
      await db
          .collection('tickets')
          .doc('t5')
          .set(_ticket('5', 'HG-100', 'ready', '200', returned: true));
      await db
          .collection('tickets')
          .doc('t6')
          .set(_ticket('6', 'HG-100', 'ready', '200', returned: true));
      await db
          .collection('tickets')
          .doc('t7')
          .set(_ticket('7', 'ZX-9', 'ready', '200', returned: true));
      await _pump(tester, db, const ShipmentPage(bonNumber: '200'));
      expect(find.byKey(const Key('shipment-return')), findsNothing);
      await tester.tap(find.byKey(const Key('ship-ticket-t5')));
      await tester.pumpAndSettle();
      expect(find.text('ticket t5'), findsOneWidget);
    },
  );

  testWidgets('detail: unknown bon', (tester) async {
    await _pump(tester, await _seed(), const ShipmentPage(bonNumber: '999'));
    expect(find.byKey(const Key('shipment-missing')), findsOneWidget);
  });
}
