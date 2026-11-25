import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/data/search_index.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/core/widgets/ref_text.dart';
import 'package:islah/features/tickets/tickets_page.dart';
import 'package:islah/features/tickets/widgets/reception_row.dart';
import 'package:islah/features/tickets/widgets/ticket_row.dart';
import 'package:islah/l10n/app_localizations.dart';

Future<void> _ticket(
  FakeFirebaseFirestore db, {
  required String id,
  required String recId,
  required int seq,
  required int index,
  required String status,
  required String name,
  required String ref,
  bool missing = false,
  int updated = 0,
  int cycles = 0,
}) async {
  final recNumber = 'R26-${seq.toString().padLeft(4, '0')}';
  final number = '$recNumber-$index';
  await db.collection('tickets').doc(id).set({
    'number': number,
    'receptionId': recId,
    'receptionNumber': recNumber,
    'index': index,
    'status': status,
    'missing': missing,
    'customer': {
      'id': 'c',
      'name': name,
      'phone': '0558471266',
      'hasWhatsapp': true,
      'wilaya': 16,
      'commune': 'Alger',
    },
    'productRef': ref,
    'receivedAt': Timestamp.fromDate(DateTime(2026, 3, 1)),
    'updatedAt': Timestamp.fromDate(
      DateTime(2026, 3, 1).add(Duration(hours: updated)),
    ),
    'cycles': [
      for (var i = 1; i <= cycles; i++)
        {
          'n': i,
          'bonNumber': 'B-$i',
          'sentAt': Timestamp.fromDate(DateTime(2026, 3, 2)),
        },
    ],
    'search': ticketTokens(
      number: number,
      receptionNumber: recNumber,
      customerName: name,
      customerPhone: '0558471266',
      productRef: ref,
    ),
  });
}

Future<FakeFirebaseFirestore> _seed() async {
  final db = FakeFirebaseFirestore();
  await _ticket(
    db,
    id: 't1',
    recId: 'r1',
    seq: 1,
    index: 1,
    status: 'received',
    name: 'Samir Haddad',
    ref: 'AX-100',
    updated: 1,
  );
  await _ticket(
    db,
    id: 't2',
    recId: 'r1',
    seq: 1,
    index: 2,
    status: 'ready',
    name: 'Samir Haddad',
    ref: 'AX-200',
    updated: 2,
    cycles: 2,
  );
  await _ticket(
    db,
    id: 't3',
    recId: 'r2',
    seq: 2,
    index: 1,
    status: 'at_soficlef',
    name: 'Nadia Messaoud',
    ref: 'BX-300',
    updated: 3,
  );
  await _ticket(
    db,
    id: 't4',
    recId: 'r2',
    seq: 2,
    index: 2,
    status: 'at_soficlef',
    missing: true,
    name: 'Nadia Messaoud',
    ref: 'BX-400',
    updated: 4,
  );
  for (final r in [
    ('r1', 1, 'Samir Haddad', {'received': 1, 'ready': 1}),
    ('r2', 2, 'Nadia Messaoud', {'at_soficlef': 2, 'missing': 1}),
  ]) {
    await db.collection('receptions').doc(r.$1).set({
      'number': 'R26-000${r.$2}',
      'customer': {
        'id': 'c',
        'name': r.$3,
        'phone': '0558471266',
        'hasWhatsapp': true,
        'wilaya': 16,
        'commune': 'Alger',
      },
      'lines': <Object>[],
      'ticketIds': ['a', 'b'],
      'counts': r.$4,
      'createdAt': Timestamp.fromDate(DateTime(2026, 3, r.$2)),
      'createdBy': 'u1',
    });
  }
  return db;
}

Future<GoRouter> _pump(
  WidgetTester tester, {
  FakeFirebaseFirestore? db,
  DisplayStatus? initialStatus,
  String lang = 'fr',
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => TicketsPage(initialStatus: initialStatus),
      ),
      GoRoute(
        path: '/ticket/:id',
        builder: (_, s) =>
            Scaffold(body: Text('ticket ${s.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/reception/:id',
        builder: (_, s) =>
            Scaffold(body: Text('reception ${s.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        firestoreProvider.overrideWithValue(db ?? await _seed()),
        statusCountsProvider.overrideWith(
          (ref) async => {
            DisplayStatus.received: 1,
            DisplayStatus.ready: 1,
            DisplayStatus.atSoficlef: 1,
            DisplayStatus.missing: 1,
          },
        ),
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
  return router;
}

Future<void> _tapChip(WidgetTester tester, String name) async {
  final chip = find.byKey(Key('chip-$name'));
  final scrollable = find.descendant(
    of: find.byKey(const Key('tickets-chips')),
    matching: find.byType(Scrollable),
  );
  if (chip.evaluate().isEmpty) {
    // The chips list is lazy: go back to the start, then forward until the chip is built.
    await tester.drag(scrollable, const Offset(5000, 0));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(chip, 80, scrollable: scrollable);
  }
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
}

void main() {
  testWidgets('lists all devices newest first with a row each', (tester) async {
    await _pump(tester);
    expect(find.byType(TicketRow), findsNWidgets(4));
    final firstRow = tester.widget<TicketRow>(find.byType(TicketRow).first);
    expect(firstRow.ticket.id, 't4');
    expect(find.text('AX-100'), findsOneWidget);
    expect(find.text('R26-0001-2'), findsOneWidget);
    expect(
      find.textContaining('Cycle 2'),
      findsOneWidget,
    ); // cycle badge only when cycle > 1
  });

  testWidgets('chips filter by status, missing is separate from at SOFICLEF', (
    tester,
  ) async {
    await _pump(tester);
    await _tapChip(tester, 'ready');
    await tester.pumpAndSettle();
    expect(find.byType(TicketRow), findsOneWidget);
    expect(find.text('AX-200'), findsOneWidget);

    await _tapChip(tester, 'missing');
    await tester.pumpAndSettle();
    expect(find.byType(TicketRow), findsOneWidget);
    expect(find.text('BX-400'), findsOneWidget);

    await _tapChip(tester, 'atSoficlef');
    await tester.pumpAndSettle();
    expect(find.byType(TicketRow), findsOneWidget);
    expect(find.text('BX-300'), findsOneWidget);

    await _tapChip(tester, 'all');
    await tester.pumpAndSettle();
    expect(find.byType(TicketRow), findsNWidgets(4));
  });

  testWidgets('initialStatus preselects the chip', (tester) async {
    await _pump(tester, initialStatus: DisplayStatus.received);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('chip-received')))
          .selected,
      isTrue,
    );
    expect(find.byType(TicketRow), findsOneWidget);
    expect(find.text('AX-100'), findsOneWidget);
  });

  testWidgets('search narrows the results after the 300 ms debounce', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byKey(const Key('tickets-search')), 'nadia');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TicketRow), findsNWidgets(4)); // not yet
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.byType(TicketRow), findsNWidgets(2));
    expect(find.text('BX-300'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('tickets-search')), 'zzzzz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('empty')), findsOneWidget);
    expect(find.text('Aucun résultat'), findsOneWidget);
  });

  testWidgets('tapping a row opens the ticket', (tester) async {
    final router = await _pump(tester);
    await tester.tap(find.text('AX-100'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/ticket/t1');
  });

  testWidgets(
    'toggle switches to receptions, with a search it groups tickets by reception',
    (tester) async {
      final router = await _pump(tester);
      await tester.tap(find.byKey(const Key('view-rcps')));
      await tester.pumpAndSettle();
      expect(find.byType(TicketRow), findsNothing);
      expect(find.byType(ReceptionRow), findsNWidgets(2));
      // newest reception first
      expect(
        tester
            .widget<ReceptionRow>(find.byType(ReceptionRow).first)
            .reception
            .id,
        'r2',
      );
      expect(find.text('R26-0002'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('tickets-search')), 'ax');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(ReceptionRow), findsOneWidget);
      expect(find.text('R26-0001'), findsOneWidget);

      await tester.tap(find.byType(ReceptionRow));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/reception/r1');
    },
  );

  testWidgets(
    'a status filter in reception view lists the receptions of the matching tickets',
    (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const Key('view-rcps')));
      await tester.pumpAndSettle();
      await _tapChip(tester, 'ready');
      await tester.pumpAndSettle();
      expect(find.byType(ReceptionRow), findsOneWidget);
      expect(find.text('R26-0001'), findsOneWidget);
    },
  );

  testWidgets('reception row splits missing from at SOFICLEF in its pills', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('view-rcps')));
    await tester.pumpAndSettle();
    final r2 = find.byWidgetPredicate(
      (w) => w is ReceptionRow && w.reception.id == 'r2',
    );
    expect(
      find.descendant(of: r2, matching: find.text('Chez SOFICLEF 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: r2, matching: find.text('Non livré 1')),
      findsOneWidget,
    );
  });

  testWidgets('loads more by raising the limit when scrolling to the end', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    for (var i = 0; i < 40; i++) {
      await _ticket(
        db,
        id: 'x$i',
        recId: 'r1',
        seq: 1,
        index: i + 1,
        status: 'received',
        name: 'Samir',
        ref: 'ZZ-$i',
        updated: i,
      );
    }
    await _pump(tester, db: db);
    final list = find.byKey(const Key('tickets-list'));
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('ZZ-0'), findsOneWidget); // oldest, beyond the first 30
  });

  testWidgets('Arabic is RTL and numbers stay LTR', (tester) async {
    await _pump(tester, lang: 'ar');
    expect(
      Directionality.of(tester.element(find.byType(TicketsPage))),
      TextDirection.rtl,
    );
    expect(find.text('لا توجد نتائج'), findsNothing);
    final number = find.text('R26-0001-1');
    expect(Directionality.of(tester.element(number)), TextDirection.ltr);
    expect(
      find.ancestor(of: number, matching: find.byType(RefText)),
      findsOneWidget,
    );
    expect(
      Directionality.of(tester.element(find.byType(TicketRow).first)),
      TextDirection.rtl,
    );
  });

  testWidgets('a navigation with a status always applies it, even when it equals the last one', (tester) async {
    final db = await _seed();
    final nav = ValueNotifier<int>(0);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          firestoreProvider.overrideWithValue(db),
          statusCountsProvider.overrideWith((ref) async => {DisplayStatus.received: 1}),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: const [Locale('ar'), Locale('fr')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          // Each Home -> list navigation builds a new widget with the same status.
          home: ValueListenableBuilder<int>(
            valueListenable: nav,
            builder: (_, n, _) => TicketsPage(initialStatus: n == 0 ? null : DisplayStatus.received),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    nav.value = 1; // Home -> "received"
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('chip-received'))).selected, isTrue);

    await _tapChip(tester, 'ready');
    await tester.pumpAndSettle();
    expect(find.text('AX-200'), findsOneWidget);
    expect(find.text('AX-100'), findsNothing);

    // Back to Home, then "received" again: a new widget, same status as the first time.
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          firestoreProvider.overrideWithValue(db),
          statusCountsProvider.overrideWith((ref) async => {DisplayStatus.received: 1}),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: const [Locale('ar'), Locale('fr')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const TicketsPage(initialStatus: DisplayStatus.received),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('chip-received'))).selected, isTrue);
    expect(find.text('AX-100'), findsOneWidget);
    expect(find.text('AX-200'), findsNothing);
  });

  testWidgets('by-reception search: receptions without a document are not shown, no placeholder', (tester) async {
    final db = await _seed();
    // A ticket whose reception document does not exist.
    await _ticket(db, id: 'g1', recId: 'ghost', seq: 9, index: 1, status: 'received', name: 'Zed', ref: 'GH-1', updated: 9);
    await _pump(tester, db: db);
    await tester.tap(find.byKey(const Key('view-rcps')));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'received');
    await tester.pumpAndSettle();
    expect(find.byType(ReceptionRow), findsOneWidget); // r1 only
    expect(find.text('R26-0001'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    // The list holds exactly the one reception row: no grey placeholder rows.
    final list = tester.widget<ListView>(find.byKey(const Key('tickets-list')));
    expect((list.childrenDelegate as SliverChildBuilderDelegate).childCount, 1);
  });

  testWidgets('by-reception search loads receptions in chunks of 30 ids', (tester) async {
    final db = FakeFirebaseFirestore();
    for (var i = 0; i < 100; i++) {
      await _ticket(db, id: 'k$i', recId: 'rc$i', seq: i, index: 1, status: 'received', name: 'Samir', ref: 'KK-$i', updated: i);
      await db.collection('receptions').doc('rc$i').set({
        'number': 'R26-${i.toString().padLeft(4, '0')}',
        'customer': {'id': 'c', 'name': 'Samir', 'phone': '0558471266', 'hasWhatsapp': true, 'wilaya': 16, 'commune': 'Alger'},
        'lines': <Object>[],
        'ticketIds': ['a'],
        'counts': {'received': 1},
        'createdAt': Timestamp.fromDate(DateTime(2026, 3, 1).add(Duration(hours: i))),
        'createdBy': 'u1',
      });
    }
    await _pump(tester, db: db);
    await tester.tap(find.byKey(const Key('view-rcps')));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'received');
    await tester.pumpAndSettle();
    final list = find.byKey(const Key('tickets-list'));
    // Page 30 -> 60 -> 90 -> 120 -> 150: one-shot reads in chunks of 30 ids each time.
    for (var i = 0; i < 8; i++) {
      await tester.drag(list, const Offset(0, -30000));
      await tester.pumpAndSettle();
    }
    expect(find.text('R26-0099'), findsNothing); // newest-first list, the oldest is not reached yet
    expect(tester.takeException(), isNull);
  });

  testWidgets('paging stops at 150 with a refine-your-search hint', (tester) async {
    final db = FakeFirebaseFirestore();
    for (var i = 0; i < 170; i++) {
      await _ticket(db, id: 'p$i', recId: 'r1', seq: 1, index: i + 1, status: 'received', name: 'Samir', ref: 'PP-$i', updated: i);
    }
    await _pump(tester, db: db);
    final list = find.byKey(const Key('tickets-list'));
    for (var i = 0; i < 10; i++) {
      await tester.drag(list, const Offset(0, -40000));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('list-capped')), findsOneWidget);
    expect(find.text('PP-0'), findsNothing); // the 150 newest only: PP-169 .. PP-20
    expect(find.text('PP-20'), findsOneWidget);
  });
}
