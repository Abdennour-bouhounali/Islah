import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/features/soficlef/pickup_wizard.dart';
import 'package:islah/features/soficlef/widgets/bon_card.dart';
import 'package:islah/l10n/app_localizations.dart';
import 'package:islah/core/widgets/search_picker.dart';

class FakeShipmentService implements ShipmentService {
  final calls =
      <
        ({
          String bon,
          DateTime date,
          SoficlefAgent agent,
          List<String> ids,
          Uint8List? scan,
        })
      >[];
  Object? error;

  @override
  Future<Shipment> create({
    required Actor by,
    required String bonNumber,
    required DateTime date,
    required SoficlefAgent agent,
    required List<String> ticketIds,
    Uint8List? scan,
  }) async {
    if (error != null) throw error!;
    calls.add((
      bon: bonNumber,
      date: date,
      agent: agent,
      ids: ticketIds,
      scan: scan,
    ));
    return Shipment(
      bonNumber: bonNumber,
      date: date,
      agent: agent,
      lines: const [],
      ticketIds: ticketIds,
      returnedCount: 0,
      closed: false,
      createdAt: date,
      createdBy: by.uid,
    );
  }
}

Map<String, dynamic> _ticket(
  String id,
  String ref,
  String status, {
  int cycles = 0,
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
    for (var i = 1; i <= cycles; i++)
      {
        'n': i,
        'bonNumber': '100$i',
        'sentAt': Timestamp.fromDate(DateTime(2026, 1, 2)),
      },
  ],
};

Future<FakeFirebaseFirestore> _seed() async {
  final db = FakeFirebaseFirestore();
  await db
      .collection('tickets')
      .doc('t1')
      .set(_ticket('1', 'HG-100', 'received'));
  await db
      .collection('tickets')
      .doc('t2')
      .set(_ticket('2', 'HG-100', 'to_resend', cycles: 1));
  await db
      .collection('tickets')
      .doc('t3')
      .set(_ticket('3', 'ZX-9', 'received'));
  await db
      .collection('tickets')
      .doc('t4')
      .set(_ticket('4', 'ZX-9', 'at_soficlef', cycles: 1));
  await db.collection('soficlefAgents').doc('a1').set({
    'firstName': 'Samir',
    'lastName': 'Haddad',
    'phone': '0661000000',
    'lastSeenAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
  });
  return db;
}

Future<void> _pump(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  FakeShipmentService svc, {
  Locale locale = const Locale('ar'),
}) async {
  tester.view.physicalSize = const Size(800, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
      GoRoute(path: '/pickup', builder: (_, _) => const PickupWizard()),
      GoRoute(
        path: '/shipment/:bon',
        builder: (_, s) =>
            Scaffold(body: Text('shipment ${s.pathParameters['bon']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        shipmentServiceProvider.overrideWithValue(svc),
        actorProvider.overrideWithValue(
          const Actor(uid: 'u1', name: 'Test', role: UserRole.agent),
        ),
      ],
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
  unawaited(router.push('/pickup'));
  await tester.pumpAndSettle();
}

Future<void> _toStep2(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('pickup-next')));
  await tester.pumpAndSettle();
}

Future<void> _fillStep2(WidgetTester tester, {String bon = '35417'}) async {
  await tester.enterText(find.byKey(const Key('pickup-bon')), bon);
  await tester.tap(find.byType(SearchPickerField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Samir Haddad').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('every waiting device is pre-selected, with the re-send badge', (
    tester,
  ) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    for (final id in ['t1', 't2', 't3']) {
      final cb = tester.widget<Checkbox>(
        find.descendant(
          of: find.byKey(Key('dev-$id')),
          matching: find.byType(Checkbox),
        ),
      );
      expect(cb.value, isTrue, reason: id);
    }
    expect(
      find.byKey(const Key('dev-t4')),
      findsNothing,
    ); // at SOFICLEF: not waiting
    expect(find.text('3 من 3 محدد'), findsOneWidget);
    expect(
      find.textContaining('الدورة 2'),
      findsOneWidget,
    ); // to_resend with 1 cycle -> cycle 2
  });

  testWidgets(
    'unchecking a group unchecks its devices and the counter follows',
    (tester) async {
      await _pump(tester, await _seed(), FakeShipmentService());
      await tester.tap(find.byKey(const Key('grp-HG-100')));
      await tester.pumpAndSettle();
      bool? v(String id) => tester
          .widget<Checkbox>(
            find.descendant(
              of: find.byKey(Key('dev-$id')),
              matching: find.byType(Checkbox),
            ),
          )
          .value;
      expect(v('t1'), isFalse);
      expect(v('t2'), isFalse);
      expect(v('t3'), isTrue);
      expect(find.text('1 من 3 محدد'), findsOneWidget);

      // one device back on: the group becomes partial
      await tester.tap(find.byKey(const Key('dev-t1')));
      await tester.pumpAndSettle();
      final grp = tester.widget<Checkbox>(
        find.descendant(
          of: find.byKey(const Key('grp-HG-100')),
          matching: find.byType(Checkbox),
        ),
      );
      expect(grp.value, isNull);
    },
  );

  testWidgets('cannot continue with nothing selected', (tester) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    await tester.tap(find.byKey(const Key('pickup-all')));
    await tester.pumpAndSettle();
    final btn = tester.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const Key('pickup-next')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(btn.onPressed, isNull);
  });

  testWidgets('empty state when nothing waits', (tester) async {
    await _pump(tester, FakeFirebaseFirestore(), FakeShipmentService());
    expect(find.byKey(const Key('pickup-empty')), findsOneWidget);
  });

  testWidgets('step 2 needs a bon number and an agent', (tester) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    await _toStep2(tester);

    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    expect(find.text('أدخل رقم الوصل'), findsOneWidget);
    expect(find.byKey(const Key('pickup-confirm')), findsNothing);

    await tester.enterText(find.byKey(const Key('pickup-bon')), '35417');
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    expect(find.text('أكمل بيانات العون'), findsOneWidget);
    expect(find.byKey(const Key('pickup-confirm')), findsNothing);

    await _fillStep2(tester);
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickup-confirm')), findsOneWidget);
  });

  testWidgets('a new agent needs first name, last name and phone', (
    tester,
  ) async {
    final svc = FakeShipmentService();
    await _pump(tester, await _seed(), svc);
    await _toStep2(tester);
    await tester.enterText(find.byKey(const Key('pickup-bon')), '1');
    await tester.tap(find.byType(SearchPickerField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ عون جديد').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('agent-name')), 'Nadir Ali');
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickup-confirm')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('agent-phone')),
      '0550 11 22 33',
    );
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickup-confirm')));
    await tester.pumpAndSettle();
    expect(svc.calls.single.agent.id, isEmpty);
    expect(svc.calls.single.agent.phone, '0550112233');
  });

  testWidgets(
    'review shows quantity per reference; confirm sends exactly the selected ids',
    (tester) async {
      final svc = FakeShipmentService();
      await _pump(tester, await _seed(), svc);
      await tester.tap(find.byKey(const Key('dev-t2'))); // leave t2 out
      await tester.pumpAndSettle();
      await _toStep2(tester);
      await _fillStep2(tester);
      await tester.tap(find.byKey(const Key('pickup-next')));
      await tester.pumpAndSettle();

      final card = find.byType(BonCard);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('HG-100')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('ZX-9')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('01')),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: card, matching: find.text('02')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('35417')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('pickup-confirm')));
      await tester.pumpAndSettle();
      expect(svc.calls, hasLength(1));
      expect(svc.calls.single.bon, '35417');
      expect(svc.calls.single.ids.toSet(), {'t1', 't3'});
      expect(svc.calls.single.agent.id, 'a1');
      expect(
        find.text('shipment 35417'),
        findsOneWidget,
      ); // replaced by the bon detail
      expect(find.textContaining('35417'), findsWidgets);
    },
  );

  testWidgets('duplicate bon goes back to step 2 with the error on the field', (
    tester,
  ) async {
    final svc = FakeShipmentService()
      ..error = const WorkflowError(WorkflowErrorCode.duplicateBon);
    await _pump(tester, await _seed(), svc);
    await _toStep2(tester);
    await _fillStep2(tester);
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickup-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickup-bon')), findsOneWidget);
    expect(find.text('هذا الوصل مسجّل من قبل'), findsOneWidget);
  });

  testWidgets('stale shows a message and stays on the review', (tester) async {
    final svc = FakeShipmentService()..error = const WorkflowError.stale();
    await _pump(tester, await _seed(), svc);
    await _toStep2(tester);
    await _fillStep2(tester);
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickup-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickup-stale')), findsOneWidget);
    expect(find.byKey(const Key('pickup-confirm')), findsOneWidget);
  });

  testWidgets('Arabic is RTL and the bon number field is LTR', (tester) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    expect(
      Directionality.of(tester.element(find.byType(PickupWizard))),
      TextDirection.rtl,
    );
    await _toStep2(tester);
    final field = tester.widget<TextField>(find.byKey(const Key('pickup-bon')));
    expect(field.textDirection, TextDirection.ltr);
    expect(field.keyboardType, TextInputType.number);
  });

  testWidgets('leaving with data entered asks for confirmation', (
    tester,
  ) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    await _toStep2(tester);
    await tester.enterText(find.byKey(const Key('pickup-bon')), '77');
    await tester.tap(find.byKey(const Key('pickup-prev')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('leave-confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('leave-stay')));
    await tester.pumpAndSettle();
    expect(find.byType(PickupWizard), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leave-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(PickupWizard), findsNothing);
  });

  testWidgets('bon number: only letters, digits and dash; Arabic digits become 0-9', (tester) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    await _toStep2(tester);
    await tester.enterText(find.byKey(const Key('pickup-bon')), 'ab/ ?#٣٤-x_.é');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('pickup-bon'))).controller!.text, 'ab34-x');
  });

  testWidgets('320 px wide, Arabic: the step 1 footer does not overflow', (tester) async {
    await _pump(tester, await _seed(), FakeShipmentService());
    tester.view.physicalSize = const Size(320, 2200);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickup-counter')), findsOneWidget);
    expect(find.byKey(const Key('pickup-next')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _toStep2(tester);
    await _fillStep2(tester);
    await tester.tap(find.byKey(const Key('pickup-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickup-confirm')), findsOneWidget); // last step, icon + long label
    expect(tester.takeException(), isNull);
  });

  testWidgets('step 1: the search narrows the list without losing the selection', (tester) async {
    final db = await _seed();
    await _pump(tester, db, FakeShipmentService());
    expect(find.byKey(const Key('pickup-search')), findsOneWidget);
    expect(find.byKey(const Key('dev-t1')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('pickup-search')), 'zx');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dev-t1')), findsNothing);
    expect(find.byKey(const Key('dev-t3')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('pickup-search')), 'R26-0001-2');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dev-t2')), findsOneWidget);
    expect(find.byKey(const Key('dev-t3')), findsNothing);

    await tester.enterText(find.byKey(const Key('pickup-search')), '');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dev-t1')), findsOneWidget);
  });

  testWidgets('step 1: the details button shows the device, its fault and its photos', (tester) async {
    final db = await _seed();
    await db.collection('tickets').doc('t1').update({'fault': 'المحرك لا يدور', 'photoIds': ['p1']});
    await _pump(tester, db, FakeShipmentService());
    expect(find.text('المحرك لا يدور'), findsOneWidget); // the fault is on the row

    await tester.tap(find.byKey(const Key('dev-info-t1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ticket-details')), findsOneWidget);
    expect(find.byKey(const Key('details-fault')), findsOneWidget);
    expect(find.byKey(const Key('details-photo-p1')), findsOneWidget);
    expect(find.text('Karim B.'), findsWidgets);

    expect(find.byKey(const Key('details-open')), findsOneWidget);
  });
}
