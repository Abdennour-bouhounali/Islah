import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/admin_edit.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/shipment_service_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/features/admin/admin_edit_sheets.dart';
import 'package:islah/features/soficlef/shipment_page.dart';
import 'package:islah/l10n/app_localizations.dart';

const _yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);
const _boss = Actor(uid: 'u-admin', name: 'Le patron', role: UserRole.admin);
const _agent = SoficlefAgent(id: '', firstName: 'Karim', lastName: 'Benali', phone: '0661000000');

AppUser _user(UserRole role) =>
    AppUser(uid: 'u-admin', displayName: 'Le patron', username: 'patron', phone: '', role: role);

/// One order of 3 devices; the first two left on bon B-1.
Future<({FakeFirebaseFirestore db, List<String> ids})> _seed() async {
  final db = FakeFirebaseFirestore();
  final rec = await FirestoreReceptionService(db, clock: () => DateTime(2026, 11, 2)).create(
    by: _yacine,
    newCustomer: const CustomerInput(
      name: 'Kamel Touati',
      phone: '0558471266',
      hasWhatsapp: true,
      wilaya: 16,
      commune: 'El Harrach',
    ),
    lines: const [ReceptionLineInput(ref: 'DCD-771', qty: 3, fault: 'ne tourne pas')],
  );
  await FirestoreShipmentService(db, clock: () => DateTime(2026, 11, 3)).create(
    by: _yacine,
    bonNumber: 'B-1',
    date: DateTime(2026, 11, 3),
    agent: _agent,
    ticketIds: rec.ticketIds.take(2).toList(),
  );
  return (db: db, ids: rec.ticketIds);
}

Future<Ticket> _ticket(FakeFirebaseFirestore db, String id) async =>
    Ticket.fromMap(id, (await db.collection(Col.tickets).doc(id).get()).data()!);

Future<List<LogEntry>> _edits(FakeFirebaseFirestore db) async {
  final q = await db.collection(Col.logs).where('action', isEqualTo: adminEditAction).get();
  return [for (final d in q.docs) LogEntry.fromMap(d.id, d.data())];
}

Future<void> _pump(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  Widget home, {
  UserRole role = UserRole.admin,
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => home),
      GoRoute(path: '/shipment/:bon', builder: (_, s) => ShipmentPage(bonNumber: s.pathParameters['bon']!)),
      GoRoute(path: '/ticket/:id', builder: (_, s) => Scaffold(body: Text('ticket ${s.pathParameters['id']}'))),
      GoRoute(path: '/return', builder: (_, _) => const Scaffold(body: Text('return'))),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        actorProvider.overrideWithValue(role == UserRole.admin ? _boss : _yacine),
        currentUserProvider.overrideWithValue(_user(role)),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('fr'),
        theme: AppTheme.light(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A page with one button that opens a sheet.
Widget _opener(Future<Object?> Function(BuildContext context) open) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: FilledButton(key: const Key('open'), onPressed: () => open(context), child: const Text('open')),
        ),
      ),
    );

void main() {
  testWidgets('device: the reference is required, then saved with its log line', (tester) async {
    final s = await _seed();
    final t = await _ticket(s.db, s.ids[2]);
    await _pump(tester, s.db, _opener((c) => showDeviceInfoSheet(c, t)));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('ae-ref')), '  ');
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Indiquez la référence'), findsOneWidget);
    expect(await _edits(s.db), isEmpty);

    await tester.enterText(find.byKey(const Key('ae-ref')), 'DCD-999');
    await tester.enterText(find.byKey(const Key('ae-fault')), 'chauffe');
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();

    final after = await _ticket(s.db, s.ids[2]);
    expect(after.productRef, 'DCD-999');
    expect(after.fault, 'chauffe');
    expect((await _edits(s.db)).single.data['kind'], EditKind.deviceInfo);
    expect(find.byKey(const Key('ae-confirm')), findsNothing);
  });

  testWidgets('status: a reason is required; any status can be forced', (tester) async {
    final s = await _seed();
    final t = await _ticket(s.db, s.ids[2]);
    await _pump(tester, s.db, _opener((c) => showDeviceStatusSheet(c, t)));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();

    // Its own status is not offered, and nothing can be confirmed before a choice.
    expect(find.byKey(const Key('ae-status-received')), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(const Key('ae-confirm'))).onPressed, isNull);

    await tester.tap(find.byKey(const Key('ae-status-ready')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Indiquez le motif'), findsOneWidget);
    expect((await _ticket(s.db, s.ids[2])).status, TicketStatus.received);

    await tester.enterText(find.byKey(const Key('ae-reason')), 'erreur de saisie');
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();

    expect((await _ticket(s.db, s.ids[2])).status, TicketStatus.ready);
    final log = (await _edits(s.db)).single;
    expect(log.data['kind'], EditKind.deviceStatus);
    expect(log.data['from'], 'received');
    expect(log.data['to'], 'ready');
  });

  testWidgets('a refusal is explained and nothing is written', (tester) async {
    final s = await _seed();
    final t = await _ticket(s.db, s.ids[2]); // never left on a bon
    await _pump(tester, s.db, _opener((c) => showDeviceStatusSheet(c, t)));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ae-status-atSoficlef')));
    await tester.enterText(find.byKey(const Key('ae-reason')), 'x');
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();

    final l = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.text(l.aeErrNoBon), findsOneWidget);
    expect(await _edits(s.db), isEmpty);
  });

  testWidgets('bon page, admin: add a waiting device, take one out', (tester) async {
    final s = await _seed();
    await _pump(tester, s.db, const ShipmentPage(bonNumber: 'B-1'));
    expect(find.byKey(const Key('shipment-edit')), findsOneWidget);
    expect(find.byKey(Key('ship-ticket-${s.ids[2]}')), findsNothing);

    await tester.tap(find.byKey(const Key('shipment-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('ae-add-${s.ids[2]}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('ship-ticket-${s.ids[2]}')), findsOneWidget);
    expect((await _ticket(s.db, s.ids[2])).status, TicketStatus.atSoficlef);

    await tester.tap(find.byKey(Key('ship-remove-${s.ids[0]}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('ship-ticket-${s.ids[0]}')), findsNothing);
    final out = await _ticket(s.db, s.ids[0]);
    expect(out.status, TicketStatus.received);
    expect(out.cycles, isEmpty);
    expect([for (final e in await _edits(s.db)) e.data['kind']], unorderedEquals([EditKind.bonAdd, EditKind.bonRemove]));
  });

  testWidgets('bon page, admin: a renumbered bon opens at its new number', (tester) async {
    final s = await _seed();
    await _pump(tester, s.db, const ShipmentPage(bonNumber: 'B-1'));
    await tester.tap(find.byKey(const Key('shipment-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ae-bon-number')), 'B-2');
    await tester.tap(find.byKey(const Key('ae-confirm')));
    await tester.pumpAndSettle();

    expect((await s.db.collection(Col.shipments).doc('B-2').get()).exists, isTrue);
    expect((await _ticket(s.db, s.ids[0])).cycles.single.bonNumber, 'B-2');
    expect(find.byKey(Key('ship-ticket-${s.ids[0]}')), findsOneWidget);
    expect(find.byKey(const Key('shipment-missing')), findsNothing);
  });

  testWidgets('bon page, agent: no correction is offered', (tester) async {
    final s = await _seed();
    await _pump(tester, s.db, const ShipmentPage(bonNumber: 'B-1'), role: UserRole.agent);
    expect(find.byKey(Key('ship-ticket-${s.ids[0]}')), findsOneWidget);
    expect(find.byKey(const Key('shipment-edit')), findsNothing);
    expect(find.byKey(const Key('shipment-add')), findsNothing);
    expect(find.byKey(Key('ship-remove-${s.ids[0]}')), findsNothing);
  });
}
