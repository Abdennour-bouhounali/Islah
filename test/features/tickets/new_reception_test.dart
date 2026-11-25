import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/search_index.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/features/tickets/new_reception_controller.dart';
import 'package:islah/features/tickets/new_reception_page.dart';
import 'package:islah/l10n/app_localizations.dart';

const _actor = Actor(uid: 'u1', name: 'Yacine', role: UserRole.agent);

class _Call {
  _Call(this.customerId, this.newCustomer, this.lines);
  final String? customerId;
  final CustomerInput? newCustomer;
  final List<ReceptionLineInput> lines;
}

class _FakeService implements ReceptionService {
  final calls = <_Call>[];
  Object? failWith;
  Completer<void>? gate;

  @override
  Future<Reception> create({
    required Actor by,
    String? customerId,
    CustomerInput? newCustomer,
    required List<ReceptionLineInput> lines,
  }) async {
    calls.add(_Call(customerId, newCustomer, lines));
    if (gate != null) await gate!.future;
    if (failWith != null) throw failWith!;
    return Reception(
      id: 'rec1',
      number: 'R26-0001',
      customer: const CustomerSnap(
        id: 'c1',
        name: 'x',
        phone: '0558471266',
        hasWhatsapp: true,
        wilaya: 16,
        commune: 'El Harrach',
      ),
      lines: const [],
      ticketIds: const [],
      counts: const {},
      createdAt: DateTime(2026, 11, 24),
      createdBy: 'u1',
    );
  }
}

Future<void> _seedCustomer(FakeFirebaseFirestore db) async {
  await db.collection(Col.customers).doc('c1').set({
    'name': 'Kamel Touati',
    'phone': '0558471266',
    'hasWhatsapp': true,
    'wilaya': 16,
    'commune': 'El Harrach',
    'search': customerTokens(
      name: 'Kamel Touati',
      phone: '0558471266',
      commune: 'El Harrach',
    ),
  });
  await db.collection(Col.customerPhones).doc('0558471266').set({
    'customerId': 'c1',
  });
}

Future<({FakeFirebaseFirestore db, _FakeService svc})> _pump(
  WidgetTester tester, {
  String lang = 'ar',
}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  await _seedCustomer(db);
  final svc = _FakeService();
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const NewReceptionPage()),
      GoRoute(
        path: '/reception/:id/done',
        builder: (_, s) => Text('DONE ${s.pathParameters['id']}'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        receptionServiceProvider.overrideWithValue(svc),
        actorProvider.overrideWithValue(_actor),
        currentUserProvider.overrideWithValue(null),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: Locale(lang),
        supportedLocales: const [Locale('ar'), Locale('fr')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db: db, svc: svc);
}

Future<void> _pickKamel(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('cust-search')), 'kamel');
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('cust-c1')));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('save')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cannot submit without customer or ref', (tester) async {
    final h = await _pump(tester);
    await _save(tester);
    expect(h.svc.calls, isEmpty);
    expect(find.byKey(const Key('err-client')), findsOneWidget);

    await _pickKamel(tester);
    await _save(tester);
    expect(h.svc.calls, isEmpty, reason: 'ref is still empty');

    await tester.enterText(find.byKey(const Key('line-ref-0')), 'dcd-771');
    await _save(tester);
    expect(h.svc.calls, hasLength(1));
  });

  testWidgets('quantity buttons clamp at 1 and 50 and the total updates', (
    tester,
  ) async {
    await _pump(tester);
    String qty() => (tester.widget<Text>(find.byKey(const Key('qty-0')))).data!;

    await tester.tap(find.byKey(const Key('qty-dec-0')));
    await tester.pump();
    expect(qty(), '1');

    for (var i = 0; i < 60; i++) {
      await tester.tap(find.byKey(const Key('qty-inc-0')));
    }
    await tester.pump();
    expect(qty(), '50');
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    expect(find.text(ar.sumLines(ar.nUnits(50), ar.nRefs(1))), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-line')));
    await tester.pump();
    expect(find.text(ar.sumLines(ar.nUnits(51), ar.nRefs(2))), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-line-1')));
    await tester.pump();
    expect(find.text(ar.sumLines(ar.nUnits(50), ar.nRefs(1))), findsOneWidget);
    expect(
      find.byKey(const Key('remove-line-0')),
      findsNothing,
      reason: 'cannot remove the only line',
    );
  });

  testWidgets('two lines 5 + 2 call the service with the right inputs', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _pickKamel(tester);
    await tester.enterText(find.byKey(const Key('line-ref-0')), 'dcd-771');
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('qty-inc-0')));
    }
    await tester.tap(find.byKey(const Key('fault-0-البطارية')));
    await tester.tap(find.byKey(const Key('add-line')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('line-ref-1')), 'dcd-791');
    await tester.tap(find.byKey(const Key('qty-inc-1')));
    await tester.pump();
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    expect(find.text(ar.sumLines(ar.nUnits(7), ar.nRefs(2))), findsOneWidget);

    await _save(tester);
    final call = h.svc.calls.single;
    expect(call.customerId, 'c1');
    expect(call.newCustomer, isNull);
    expect(call.lines.map((l) => (l.ref, l.qty, l.fault)), [
      ('DCD-771', 5, 'البطارية'),
      ('DCD-791', 2, null),
    ]);
    expect(find.text('DONE rec1'), findsOneWidget);
  });

  testWidgets('new customer fields are validated and sent normalised', (
    tester,
  ) async {
    final h = await _pump(tester, lang: 'fr');
    await tester.tap(find.byKey(const Key('new-customer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nc-name')), ' Sara Bensalem ');
    await tester.enterText(find.byKey(const Key('nc-phone')), '0661 22 33 44');
    await tester.enterText(find.byKey(const Key('line-ref-0')), 'abc1');
    await _save(tester);
    expect(h.svc.calls, isEmpty, reason: 'commune missing');

    await tester.tap(find.byKey(const Key('nc-commune-16')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alger-Centre — الجزائر الوسطى').last);
    await tester.pumpAndSettle();
    await _save(tester);
    final n = h.svc.calls.single.newCustomer!;
    expect(
      (n.name, n.phone, n.commune, n.wilaya, n.hasWhatsapp),
      ('Sara Bensalem', '0661223344', 'Alger-Centre', 16, true),
    );
  });

  testWidgets('typing an existing phone offers to select that customer', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('new-customer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nc-phone')), '0558471266');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dup-use')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dup-use')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('selected-customer')), findsOneWidget);
    expect(find.text('Kamel Touati'), findsOneWidget);
  });

  testWidgets(
    'phoneExists from the service selects the existing customer and keeps the data',
    (tester) async {
      final h = await _pump(tester);
      h.svc.failWith = const WorkflowError(WorkflowErrorCode.phoneExists, 'c1');
      await tester.tap(find.byKey(const Key('new-customer')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('nc-name')), 'Kamel');
      await tester.enterText(
        find.byKey(const Key('nc-phone')),
        '0558 47 12 66',
      );
      await tester.tap(find.byKey(const Key('nc-commune-16')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الحراش — El Harrach').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('line-ref-0')), 'dcd-771');
      await _save(tester);

      expect(h.svc.calls, hasLength(1));
      expect(find.byKey(const Key('dup-hint')), findsOneWidget);
      expect(find.byKey(const Key('selected-customer')), findsOneWidget);
      expect(find.text('DONE rec1'), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('line-ref-0')))
            .controller!
            .text,
        'DCD-771',
      );
    },
  );

  testWidgets('other errors show an inline message and keep the typed data', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _pickKamel(tester);
    await tester.enterText(find.byKey(const Key('line-ref-0')), 'dcd-771');
    h.svc.failWith = StateError('boom');
    await _save(tester);
    expect(find.byKey(const Key('form-error')), findsOneWidget);
    expect(find.text('حدث خطأ، حاول مجددًا'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('line-ref-0')))
          .controller!
          .text,
      'DCD-771',
    );
    expect(find.byKey(const Key('selected-customer')), findsOneWidget);
  });

  testWidgets('works in Arabic (RTL) and French (LTR)', (tester) async {
    await _pump(tester);
    expect(
      Directionality.of(tester.element(find.byType(NewReceptionPage))),
      TextDirection.rtl,
    );
    expect(find.text('حفظ الاستلام'), findsOneWidget);
  });

  testWidgets('French layout', (tester) async {
    await _pump(tester, lang: 'fr');
    expect(
      Directionality.of(tester.element(find.byType(NewReceptionPage))),
      TextDirection.ltr,
    );
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.text(fr.sumLines(fr.nUnits(1), fr.nRefs(1))), findsOneWidget);
  });

  testWidgets('Arabic-Indic digits typed in the phone and reference fields become 0-9', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byKey(const Key('cust-search')), 'zzz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('new-customer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nc-phone')), '٠٥٥٨٤٧١٢٦٦');
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('nc-phone'))).controller!.text, '0558471266');
    await tester.enterText(find.byKey(const Key('line-ref-0')), 'dcd-٧٧١');
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('line-ref-0'))).controller!.text, 'DCD-771');
  });

  testWidgets('back navigation is blocked while the save is in flight', (tester) async {
    final h = await _pump(tester);
    final gate = Completer<void>();
    h.svc.gate = gate;
    await _pickKamel(tester);
    await tester.enterText(find.byKey(const Key('line-ref-0')), 'dcd-771');
    await tester.tap(find.byKey(const Key('save')));
    await tester.pump();
    final pop = tester.widget<PopScope>(find.byType(PopScope).first);
    expect(pop.canPop, isFalse);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('DONE rec1'), findsOneWidget);
  });

  test('a save that finishes after the form was left is still reported as created', () async {
    final svc = _FakeService();
    final gate = Completer<void>();
    svc.gate = gate;
    final container = ProviderContainer(overrides: [
      receptionServiceProvider.overrideWithValue(svc),
      actorProvider.overrideWithValue(_actor),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(newReceptionProvider, (_, _) {});
    final ctl = container.read(newReceptionProvider.notifier);
    ctl.selectCustomer(const Customer(
      id: 'c1',
      name: 'Kamel',
      phone: '0558471266',
      hasWhatsapp: true,
      wilaya: 16,
      commune: 'El Harrach',
    ));
    ctl.setRef(0, 'dcd-771');
    final result = ctl.submit();
    await Future<void>.delayed(Duration.zero);
    sub.close(); // the page is gone: the autoDispose notifier is disposed
    await Future<void>.delayed(const Duration(milliseconds: 10));
    gate.complete();
    expect(await result, 'rec1');
    expect(svc.calls, hasLength(1));
  });
}
