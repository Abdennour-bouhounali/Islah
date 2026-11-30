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
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/features/soficlef/return_controller.dart';
import 'package:islah/features/soficlef/return_wizard.dart';
import 'package:islah/l10n/app_localizations.dart';
import 'package:islah/core/widgets/search_picker.dart';

const _actor = Actor(uid: 'u1', name: 'Yacine', role: UserRole.agent);

class FakeReturnService implements ReturnService {
  Object? error;

  /// When set, `create` waits for it (a save still in flight).
  Completer<void>? gate;
  final calls = <Map<String, dynamic>>[];

  @override
  Future<ReturnDoc> create({
    required Actor by,
    required String docNumber,
    required DateTime date,
    required SoficlefAgent agent,
    required List<String> bonNumbers,
    required List<ReturnUnit> units,
    List<UnmatchedLine> unmatched = const [],
    List<Uint8List> scans = const [],
  }) async {
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    calls.add({
      'by': by,
      'docNumber': docNumber,
      'date': date,
      'agent': agent,
      'bonNumbers': bonNumbers,
      'units': units,
      'unmatched': unmatched,
      'scans': scans,
    });
    return ReturnDoc(
      id: 'ret1',
      docNumber: docNumber,
      date: date,
      agent: agent,
      bonNumbers: bonNumbers,
      units: units,
      unmatched: unmatched,
      createdAt: DateTime.now(),
      createdBy: by.uid,
    );
  }
}

/// Records "Resend" calls; every other workflow method is unused here.
class FakeWorkflow implements TicketWorkflow {
  final resent = <String>[];

  @override
  Future<void> resend({required Actor by, required String ticketId, String? reason}) async {
    resent.add(ticketId);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Records shipments created for a resend.
class FakeShipmentService implements ShipmentService {
  final calls = <({String bon, SoficlefAgent agent, List<String> ids})>[];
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
    calls.add((bon: bonNumber, agent: agent, ids: ticketIds));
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

Future<FakeFirebaseFirestore> _seed({String suffix = ''}) async {
  final db = FakeFirebaseFirestore();
  Future<void> ticket(
    String id,
    String ref,
    String bon, {
    bool missing = false,
    String status = 'at_soficlef',
  }) => db.collection(Col.tickets).doc(id).set({
    'number': 'R26-0001-$id$suffix',
    'status': status,
    'missing': missing,
    'productRef': ref,
    'currentBon': bon,
    'customer': {'id': 'c1', 'name': 'Karim B.'},
    'cycles': [],
  });
  await ticket('t1', 'DCD-771', 'B1');
  await ticket('t2', 'DCD-771', 'B1', missing: true);
  await ticket('t3', 'DCD-791', 'B1');
  await ticket('t4', 'DCD-500', 'B2');
  await ticket(
    't5',
    'DCD-500',
    'B1',
    status: 'ready',
  ); // not at SOFICLEF: never listed
  Future<void> bon(String id, int n, int back) =>
      db.collection(Col.shipments).doc(id).set({
        'date': Timestamp.fromDate(DateTime(2026, 11, 1)),
        'agent': {
          'id': 'a1',
          'firstName': 'Sami',
          'lastName': 'K',
          'phone': '0555000000',
        },
        'ticketIds': [for (var i = 0; i < n; i++) 'x$i'],
        'returnedCount': back,
        'status': 'open',
      });
  await bon('B1', 4, 1);
  await bon('B2', 2, 0);
  await db.collection(Col.soficlefAgents).doc('a1').set({
    'firstName': 'Sami',
    'lastName': 'Kaci',
    'phone': '0555000000',
    'lastSeenAt': Timestamp.fromDate(DateTime(2026, 11, 1)),
  });
  return db;
}

class _Harness {
  _Harness(this.tester, this.service, this.router);
  final WidgetTester tester;
  final FakeReturnService service;
  final GoRouter router;

  ProviderContainer get container =>
      ProviderScope.containerOf(tester.element(find.byType(ReturnWizard)));
  ReturnState state(String? bon) =>
      container.read(returnControllerProvider(bon));

  Future<void> tap(String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  /// Chooses the known agent "Sami Kaci" in the shared agent picker.
  Future<void> pickAgent() async {
    await tester.tap(find.byType(SearchPickerField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Sami Kaci').last);
    await tester.pumpAndSettle();
  }

  Future<void> toStep2({List<String> bons = const ['B1']}) async {
    await pickAgent();
    for (final b in bons) {
      if (state(null).bons.contains(b) == false) await tap('bon-$b');
    }
    await tap('next');
  }
}

Future<_Harness> _pump(
  WidgetTester tester, {
  String? bonNumber,
  String lang = 'fr',
  FakeReturnService? service,
  bool fromBonPage = false,
  Size size = const Size(800, 4000),
  String suffix = '',
  FakeWorkflow? workflow,
  FakeShipmentService? shipments,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final svc = service ?? FakeReturnService();
  final db = await _seed(suffix: suffix);
  final router = GoRouter(
    initialLocation: fromBonPage ? '/shipment/$bonNumber' : '/return',
    routes: [
      GoRoute(
        path: '/return',
        builder: (_, _) => ReturnWizard(bonNumber: bonNumber),
      ),
      GoRoute(
        path: '/tickets',
        builder: (_, _) => const Scaffold(body: Text('TICKETS-PAGE')),
      ),
      GoRoute(
        path: '/shipment/:bon',
        builder: (_, s) =>
            Scaffold(body: Text('BON-PAGE-${s.pathParameters['bon']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        returnServiceProvider.overrideWithValue(svc),
        actorProvider.overrideWithValue(_actor),
        ticketWorkflowProvider.overrideWithValue(workflow ?? FakeWorkflow()),
        shipmentServiceProvider.overrideWithValue(shipments ?? FakeShipmentService()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: Locale(lang),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (fromBonPage) {
    unawaited(router.push('/return'));
    await tester.pumpAndSettle();
  }
  return _Harness(tester, svc, router);
}

void main() {
  testWidgets('opening with a bon number pre-selects it', (tester) async {
    final h = await _pump(tester, bonNumber: 'B2');
    expect(h.state('B2').bons, {'B2'});
    final chip = tester.widget<FilterChip>(find.byKey(const Key('bon-B2')));
    expect(chip.selected, isTrue);
    expect(
      tester.widget<FilterChip>(find.byKey(const Key('bon-B1'))).selected,
      isFalse,
    );
    expect(find.text('N° B1  1/4'), findsOneWidget);
  });

  testWidgets('only the devices at SOFICLEF of the selected bons appear', (
    tester,
  ) async {
    final h = await _pump(tester);
    await h.toStep2(bons: ['B1']);
    expect(find.byKey(const Key('device-t1')), findsOneWidget);
    expect(find.byKey(const Key('device-t2')), findsOneWidget);
    expect(find.byKey(const Key('device-t3')), findsOneWidget);
    expect(find.byKey(const Key('device-t4')), findsNothing); // other bon
    expect(find.byKey(const Key('device-t5')), findsNothing); // not at SOFICLEF
    expect(find.text('3'), findsWidgets);
  });

  testWidgets('step 1 needs a bon and an agent', (tester) async {
    final h = await _pump(tester);
    await h.tap('next');
    expect(
      find.text(
        AppLocalizations.of(tester.element(find.byType(ReturnWizard))).errBons,
      ),
      findsOneWidget,
    );
    await h.tap('bon-B1');
    await h.tap('next');
    expect(
      find.text(
        AppLocalizations.of(tester.element(find.byType(ReturnWizard))).errAgent,
      ),
      findsOneWidget,
    );
    expect(h.state(null).step, 1);
  });

  testWidgets('shows the missing badge and counts devices without a verdict', (
    tester,
  ) async {
    final h = await _pump(tester);
    await h.toStep2();
    expect(
      find.descendant(
        of: find.byKey(const Key('device-t2')),
        matching: find.text('لم يصل'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('device-t2')),
        matching: find.text('Non livré'),
      ),
      findsOneWidget,
    );
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.text(fr.untouchedN(3)), findsOneWidget);
    await h.tap('v-t1-repar');
    expect(find.text(fr.untouchedN(2)), findsOneWidget);
  });

  testWidgets(
    'apply to all in a reference group sets every device of the group',
    (tester) async {
      final h = await _pump(tester);
      await h.toStep2();
      await h.tap('gv-DCD-771-hg');
      expect(h.state(null).choiceOf('t1').verdict, Verdict.hg);
      expect(h.state(null).choiceOf('t2').verdict, Verdict.hg);
      expect(
        h.state(null).choiceOf('t3').verdict,
        isNull,
      ); // other reference untouched
      // Same verdict for every copy: their cards are hidden.
      expect(find.byKey(const Key('device-t1')), findsNothing);
      await h.tap('copies-DCD-771');
      expect(find.byKey(const Key('device-t1')), findsOneWidget);
      await h.tap('v-t2-avoir'); // one device can differ afterwards
      expect(h.state(null).choiceOf('t2').verdict, Verdict.avoir);
      expect(h.state(null).choiceOf('t1').verdict, Verdict.hg);
    },
  );

  test('device search matches every kind of data, words in any order', () {
    final t = Ticket.fromMap('t9', {
      'number': 'R26-0052-3',
      'receptionNumber': 'R26-0052',
      'status': 'at_soficlef',
      'productRef': 'DCD-771',
      'currentBon': 'B-4410',
      'fault': 'Ne démarre pas',
      'customer': {'id': 'c1', 'name': 'Karim Benali', 'phone': '0558 47 12 66', 'commune': 'Sétif'},
      'cycles': [],
    });
    for (final q in [
      '',
      'R26-0052-3',
      'r2600523',
      '0052',
      'karim',
      'benali karim',
      '0558471266',
      '0558 47',
      '1266',
      'dcd771',
      'DCD-77',
      'B-4410',
      '4410',
      'demarre',
      'setif',
    ]) {
      expect(matchesDeviceSearch(t, q), isTrue, reason: q);
    }
    for (final q in ['samir', 'DCD-500', 'karim samir', '9999']) {
      expect(matchesDeviceSearch(t, q), isFalse, reason: q);
    }
  });

  testWidgets('the search filters the devices, and "all REPAR" applies to those shown', (tester) async {
    final h = await _pump(tester);
    await h.toStep2();
    await tester.enterText(find.byKey(const Key('device-search')), 'dcd-791');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-t3')), findsOneWidget);
    expect(find.byKey(const Key('device-t1')), findsNothing);
    expect(find.text('1 / 3'), findsOneWidget);
    await h.tap('all-repar');
    expect(h.state(null).choiceOf('t3').verdict, Verdict.repar);
    expect(h.state(null).choiceOf('t1').verdict, isNull);
    await tester.enterText(find.byKey(const Key('device-search')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-search-empty')), findsOneWidget);
    await h.tap('device-search-clear');
    expect(find.byKey(const Key('device-t1')), findsOneWidget);
  });

  testWidgets('copies are shown while verdicts differ, and can be hidden', (tester) async {
    final h = await _pump(tester);
    await h.toStep2();
    expect(find.byKey(const Key('device-t1')), findsOneWidget);
    await h.tap('v-t1-repar');
    await h.tap('v-t2-avoir');
    expect(find.byKey(const Key('device-t1')), findsOneWidget);
    await h.tap('copies-DCD-771');
    expect(find.byKey(const Key('device-t1')), findsNothing);
    await h.tap('copies-DCD-771');
    expect(find.byKey(const Key('device-t2')), findsOneWidget);
    // A single copy has no toggle.
    expect(find.byKey(const Key('copies-DCD-791')), findsNothing);
  });

  testWidgets('NO REPAR asks for a resend; the new bon sends it back after the return', (tester) async {
    final wf = FakeWorkflow();
    final ships = FakeShipmentService();
    final h = await _pump(tester, workflow: wf, shipments: ships);
    await h.toStep2();
    await h.tap('v-t3-norepar');
    expect(find.byKey(const Key('resend-bon')), findsOneWidget);
    // A bon of this return is refused.
    await tester.enterText(find.byKey(const Key('resend-bon')), 'B1');
    await h.tap('resend-confirm');
    expect(find.byKey(const Key('resend-bon')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('resend-bon')), 'B9');
    await h.tap('resend-confirm');
    expect(h.state(null).choiceOf('t3').resendBon, 'B9');
    expect(find.byKey(const Key('rs-t3')), findsOneWidget);
    await h.tap('next');
    expect(find.byKey(const Key('sum-resend-B9')), findsOneWidget);
    await h.tap('confirm');
    expect(h.service.calls, hasLength(1));
    expect(wf.resent, ['t3']);
    expect(ships.calls.single.bon, 'B9');
    expect(ships.calls.single.ids, ['t3']);
    expect(ships.calls.single.agent.id, 'a1');
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.textContaining(fr.sumResent(1)), findsOneWidget);
  });

  testWidgets('a failed resend still keeps the saved return and says so', (tester) async {
    final ships = FakeShipmentService()..error = const WorkflowError(WorkflowErrorCode.duplicateBon, 'B9');
    final h = await _pump(tester, shipments: ships);
    await h.toStep2();
    await h.tap('v-t3-norepar');
    await tester.enterText(find.byKey(const Key('resend-bon')), 'B9');
    await h.tap('resend-confirm');
    await h.tap('next');
    await h.tap('confirm');
    expect(h.service.calls, hasLength(1));
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    // The first snackbar (return saved) is shown, then the resend failure.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(fr.rsFail('B9')), findsOneWidget);
  });

  testWidgets('NO REPAR "later" keeps the device not repaired; another verdict drops the bon', (tester) async {
    final wf = FakeWorkflow();
    final h = await _pump(tester, workflow: wf);
    await h.toStep2();
    await h.tap('v-t3-norepar');
    await h.tap('resend-later');
    expect(h.state(null).choiceOf('t3').resendBon, isNull);
    // Added afterwards from the row, then dropped by changing the verdict.
    await h.tap('resend-add');
    await tester.enterText(find.byKey(const Key('resend-bon')), 'B9');
    await h.tap('resend-confirm');
    expect(h.state(null).choiceOf('t3').resendBon, 'B9');
    await h.tap('v-t3-repar');
    expect(h.state(null).choiceOf('t3').resendBon, isNull);
    await h.tap('next');
    await h.tap('confirm');
    expect(wf.resent, isEmpty);
  });

  testWidgets('a resend bon that already exists stops before the return is saved', (tester) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('v-t3-norepar');
    await tester.enterText(find.byKey(const Key('resend-bon')), 'B2');
    await h.tap('resend-confirm');
    await h.tap('next');
    await h.tap('confirm');
    expect(h.service.calls, isEmpty);
    expect(h.state(null).failure, ReturnFailure.duplicateBon);
    expect(find.byKey(const Key('problem')), findsOneWidget);
  });

  testWidgets('"all REPAR" and the group intervention', (tester) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('all-repar');
    for (final id in ['t1', 't2', 't3']) {
      expect(h.state(null).choiceOf(id).verdict, Verdict.repar);
    }
    await tester.tap(find.byKey(const Key('giv-DCD-771')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BATTERIE').last);
    await tester.pumpAndSettle();
    expect(h.state(null).choiceOf('t1').intervention, 'BATTERIE');
    expect(h.state(null).choiceOf('t2').intervention, 'BATTERIE');
    expect(h.state(null).choiceOf('t3').intervention, 'MECANISME');
  });

  testWidgets('cannot continue with no verdict and no unmatched line', (
    tester,
  ) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('next');
    expect(h.state(null).step, 2);
    expect(find.byKey(const Key('problem')), findsOneWidget);
  });

  testWidgets(
    'a device without a verdict is not sent; NO LIVRE is sent as noLivre',
    (tester) async {
      final h = await _pump(tester);
      await h.toStep2();
      await h.tap('v-t1-repar');
      await h.tap('v-t2-nolivre');
      // t3 left alone
      await h.tap('next');
      await h.tap('confirm');
      expect(h.service.calls, hasLength(1));
      final call = h.service.calls.single;
      final units = call['units'] as List<ReturnUnit>;
      expect(units.map((u) => u.ticketId), unorderedEquals(['t1', 't2']));
      final noLivre = units.firstWhere((u) => u.ticketId == 't2');
      expect(noLivre.verdict, Verdict.noLivre);
      expect(noLivre.intervention, isNull);
      expect(noLivre.bonNumber, 'B1');
      expect(noLivre.ref, 'DCD-771');
      final repar = units.firstWhere((u) => u.ticketId == 't1');
      expect(repar.verdict, Verdict.repar);
      expect(repar.intervention, 'MECANISME');
      expect(call['bonNumbers'], ['B1']);
      expect(call['by'], _actor);
      expect((call['agent'] as SoficlefAgent).id, 'a1');
      expect(call['docNumber'], '');
    },
  );

  testWidgets(
    'unmatched lines are passed through and the document number too',
    (tester) async {
      final h = await _pump(tester);
      await tester.enterText(find.byKey(const Key('doc-number')), '034196');
      await h.toStep2();
      await h.tap('v-t1-echange');
      await h.tap('unmatched-add');
      await tester.enterText(find.byKey(const Key('um-ref')), 'ZZ-1');
      await tester.enterText(find.byKey(const Key('um-qty')), '2');
      await tester.tap(find.byKey(const Key('um-v-nolivre')));
      await tester.enterText(find.byKey(const Key('um-note')), 'pas de fiche');
      await tester.pumpAndSettle();
      await h.tap('um-save');
      expect(find.byKey(const Key('unmatched-0')), findsOneWidget);
      await h.tap('next');
      expect(find.byKey(const Key('sum-unmatched')), findsOneWidget);
      await h.tap('confirm');
      final call = h.service.calls.single;
      expect(call['docNumber'], '034196');
      final um = (call['unmatched'] as List<UnmatchedLine>).single;
      expect(um.ref, 'ZZ-1');
      expect(um.qty, 2);
      expect(um.verdict, Verdict.noLivre);
      expect(um.note, 'pas de fiche');
    },
  );

  testWidgets('only unmatched lines is enough to confirm', (tester) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('unmatched-add');
    await tester.enterText(find.byKey(const Key('um-ref')), 'ZZ-1');
    await tester.pumpAndSettle();
    await h.tap('um-save');
    await h.tap('next');
    await h.tap('confirm');
    expect(h.service.calls.single['units'], isEmpty);
  });

  testWidgets('summary counts per verdict and what remains at SOFICLEF', (
    tester,
  ) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('v-t1-repar');
    await h.tap('v-t2-nolivre');
    await h.tap('next');
    Text count(String key) => tester.widget<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.text('1')).first,
    );
    expect(count('sum-repar').data, '1');
    expect(find.byKey(const Key('sum-nolivre')), findsOneWidget);
    expect(find.byKey(const Key('sum-hg')), findsNothing);
    // rest = t3 (untouched) + t2 (NO LIVRE)
    expect(
      find.descendant(
        of: find.byKey(const Key('sum-rest')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('success leaves to the tickets list with a snackbar', (
    tester,
  ) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('v-t1-repar');
    await h.tap('v-t2-nolivre');
    await h.tap('next');
    await h.tap('confirm');
    expect(find.text('TICKETS-PAGE'), findsOneWidget);
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.textContaining(fr.retSum(fr.sumReceived(1), fr.sumMissing(1))), findsOneWidget);
  });

  testWidgets('success from a bon page pops back to it (back does not exit the app)', (tester) async {
    final h = await _pump(tester, bonNumber: 'B1', fromBonPage: true);
    expect(h.router.canPop(), isTrue); // the bon page is underneath
    await h.pickAgent();
    await h.tap('next');
    await h.tap('v-t1-repar');
    await h.tap('next');
    await h.tap('confirm');
    expect(find.byType(ReturnWizard), findsNothing);
    expect(find.text('BON-PAGE-B1'), findsOneWidget);
    expect(h.router.canPop(), isFalse); // only the bon page is left: it was popped, not replaced
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.textContaining(fr.retSum(fr.sumReceived(1), fr.sumMissing(0))), findsOneWidget);
  });

  testWidgets('back is blocked while the save is in flight and the result still shows', (tester) async {
    final svc = FakeReturnService()..gate = Completer<void>();
    final h = await _pump(tester, service: svc);
    await h.toStep2();
    await h.tap('v-t1-repar');
    await h.tap('next');
    await tester.tap(find.byKey(const Key('confirm')));
    await tester.pump();
    expect(h.state(null).busy, isTrue);
    await tester.binding.handlePopRoute(); // Android back
    await tester.pump();
    expect(find.byType(ReturnWizard), findsOneWidget);
    expect(find.byKey(const Key('leave-confirm')), findsNothing);
    svc.gate!.complete();
    await tester.pumpAndSettle();
    expect(svc.calls, hasLength(1));
    expect(find.text('TICKETS-PAGE'), findsOneWidget);
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.textContaining(fr.retSum(fr.sumReceived(1), fr.sumMissing(0))), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new agent goes through the shared picker: 9 digits minimum, digits only', (tester) async {
    final h = await _pump(tester);
    await h.tap('bon-B1');
    await tester.tap(find.byType(SearchPickerField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عون جديد').evaluate().isEmpty ? find.textContaining('Nouvel').last : find.text('عون جديد').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('agent-name')), 'Nadir Ali');
    await tester.enterText(find.byKey(const Key('agent-phone')), '0550 11');
    await tester.pumpAndSettle();
    expect(h.state(null).agent, isNull); // phone too short
    await tester.enterText(find.byKey(const Key('agent-phone')), '٠٥٥٠ 11 22 33');
    await tester.pumpAndSettle();
    final a = h.state(null).agent!;
    expect(a.id, isEmpty);
    expect(a.phone, '0550112233'); // Arabic digits converted, spaces stripped
    await h.tap('next');
    expect(h.state(null).step, 2);
  });

  testWidgets('Arabic digits typed in the document number become 0-9', (tester) async {
    final h = await _pump(tester);
    await tester.enterText(find.byKey(const Key('doc-number')), '٠٣٤١٩٦');
    expect(h.state(null).docNumber, '034196');
  });

  testWidgets('quantity of an unmatched line accepts only digits 0-9', (tester) async {
    final h = await _pump(tester);
    await h.toStep2();
    await h.tap('unmatched-add');
    await tester.enterText(find.byKey(const Key('um-ref')), 'ZZ-1');
    await tester.enterText(find.byKey(const Key('um-qty')), '٣x');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('um-qty'))).controller!.text, '3');
  });

  testWidgets('320 px wide, Arabic, very long ticket number: no overflow', (tester) async {
    final h = await _pump(
      tester,
      lang: 'ar',
      size: const Size(320, 2400),
      suffix: '-ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789',
    );
    await h.toStep2();
    expect(find.byKey(const Key('device-t2')), findsOneWidget);
    await h.tap('v-t1-repar');
    await h.tap('next');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'stale error keeps everything entered and goes back to the devices',
    (tester) async {
      final svc = FakeReturnService()..error = const WorkflowError.stale();
      final h = await _pump(tester, service: svc);
      await tester.enterText(find.byKey(const Key('doc-number')), '77');
      await h.toStep2();
      await h.tap('v-t1-repar');
      await h.tap('v-t3-hg');
      await h.tap('next');
      await h.tap('confirm');
      final s = h.state(null);
      expect(s.step, 2);
      expect(s.failure, ReturnFailure.stale);
      expect(s.busy, isFalse);
      expect(s.docNumber, '77');
      expect(s.bons, {'B1'});
      expect(s.choiceOf('t1').verdict, Verdict.repar);
      expect(s.choiceOf('t3').verdict, Verdict.hg);
      expect(find.byKey(const Key('problem')), findsOneWidget);
      // and it can be retried
      svc.error = null;
      await h.tap('next');
      await h.tap('confirm');
      expect(svc.calls, hasLength(1));
    },
  );

  testWidgets('generic error shows errGeneric and stays on the summary', (
    tester,
  ) async {
    final svc = FakeReturnService()..error = StateError('boom');
    final h = await _pump(tester, service: svc);
    await h.toStep2();
    await h.tap('v-t1-repar');
    await h.tap('next');
    await h.tap('confirm');
    expect(h.state(null).step, 3);
    expect(h.state(null).failure, ReturnFailure.generic);
    expect(h.state(null).choiceOf('t1').verdict, Verdict.repar);
  });

  testWidgets('leaving with data entered asks for confirmation', (
    tester,
  ) async {
    final h = await _pump(tester);
    await h.tap('bon-B1');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('leave-confirm')), findsOneWidget);
    await h.tap('leave-stay');
    expect(find.byType(ReturnWizard), findsOneWidget);
    expect(h.state(null).bons, {'B1'});
  });

  testWidgets('confirming the leave once closes the wizard (step 2)', (tester) async {
    final h = await _pump(tester, fromBonPage: true, bonNumber: 'B1');
    await h.pickAgent();
    await h.tap('next');
    await h.tap('v-t1-repar');
    expect(h.state('B1').step, 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await h.tap('leave-confirm');
    expect(find.byKey(const Key('leave-confirm')), findsNothing);
    expect(find.byType(ReturnWizard), findsNothing);
    expect(find.text('BON-PAGE-B1'), findsOneWidget);
  });

  testWidgets('Arabic is RTL, verdict codes are unchanged and LTR', (
    tester,
  ) async {
    final h = await _pump(tester, lang: 'ar');
    await h.toStep2();
    final ctx = tester.element(find.byKey(const Key('v-t1-repar')));
    expect(
      Directionality.of(tester.element(find.byType(ReturnWizard))),
      TextDirection.rtl,
    );
    expect(Directionality.of(ctx), TextDirection.ltr);
    for (final code in [
      'REPAR',
      'NO REPAR',
      'H.G',
      'AVOIR',
      'ÉCHANGE',
      'NO LIVRE',
    ]) {
      expect(
        find.descendant(
          of: find.byKey(const Key('device-t1')),
          matching: find.text(code),
        ),
        findsOneWidget,
        reason: code,
      );
    }
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('device-t1')).first),
      ),
      TextDirection.rtl,
    );
    final number = find.descendant(
      of: find.byKey(const Key('device-t1')),
      matching: find.text('R26-0001-t1'),
    );
    expect(Directionality.of(tester.element(number)), TextDirection.ltr);
  });
}
