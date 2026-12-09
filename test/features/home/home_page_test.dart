import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/app/router.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/features/home/home_page.dart';
import 'package:islah/features/tickets/tickets_page.dart';
import 'package:islah/l10n/app_localizations.dart';

const _user = AppUser(
  uid: 'u1',
  displayName: 'Karim Benali',
  username: 'karim',
  phone: '0550000000',
  role: UserRole.agent,
);

const _counts = <DisplayStatus, int>{
  DisplayStatus.received: 4,
  DisplayStatus.toResend: 2,
  DisplayStatus.atSoficlef: 7,
  DisplayStatus.missing: 1,
  DisplayStatus.ready: 3,
  DisplayStatus.exchange: 1,
  DisplayStatus.notRepaired: 2,
  DisplayStatus.hg: 1,
  DisplayStatus.avoir: 1,
  DisplayStatus.delivered: 9,
};

Future<GoRouter> _pump(
  WidgetTester tester, {
  String lang = 'ar',
  Future<Map<DisplayStatus, int>> Function()? counts,
  FakeFirebaseFirestore? db,
}) async {
  db ??= FakeFirebaseFirestore();
  final router = GoRouter(
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const HomePage()),
      GoRoute(
        path: Routes.tickets,
        builder: (_, s) {
          final name = s.uri.queryParameters['status'];
          return TicketsPage(
            initialStatus: name == null
                ? null
                : DisplayStatus.values.byName(name),
          );
        },
      ),
      for (final p in [
        Routes.receptionNew,
        Routes.pickup,
        Routes.ready,
        '/return',
        '/ticket/:id',
      ])
        GoRoute(
          path: p,
          builder: (_, s) => Scaffold(body: Text('page ${s.uri}')),
        ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        firestoreProvider.overrideWithValue(db),
        currentUserProvider.overrideWithValue(_user),
        statusCountsProvider.overrideWith(
          (ref) => (counts ?? () async => _counts)(),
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

void main() {
  testWidgets('shows the first name and the four live counts', (tester) async {
    await _pump(tester);
    expect(find.text('Karim'), findsOneWidget);
    // send = received + to_resend = 6; return = at_soficlef + missing = 8; hand over = 3+1+2+1+1 = 8
    expect(find.text('6 جاهز للإرسال'), findsOneWidget);
    expect(find.text('8 عند SOFICLEF'), findsOneWidget);
    expect(find.text('8 في الانتظار'), findsOneWidget);
    // where are the devices now: received 4, at SOFICLEF 8, to hand over 8, delivered 9
    expect(
      find.descendant(
        of: find.byKey(const Key('pp-received')),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('pp-at')),
        matching: find.text('8'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('pp-hand')),
        matching: find.text('8'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('pp-deliv')),
        matching: find.text('9'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('quick actions navigate', (tester) async {
    final router = await _pump(tester);
    await tester.tap(find.byKey(const Key('qa-new')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.receptionNew);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('qa-pick')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.pickup);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('qa-ret')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/return');
  });

  testWidgets('tapping a counter opens the list filtered on that status', (
    tester,
  ) async {
    final router = await _pump(tester);
    await tester.tap(find.byKey(const Key('pp-at')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.tickets);
    expect(
      router.state.uri.queryParameters['status'],
      DisplayStatus.atSoficlef.name,
    );
    final selected = tester.widget<ChoiceChip>(
      find.byKey(const Key('chip-atSoficlef')),
    );
    expect(selected.selected, isTrue);
  });

  testWidgets('the "to hand over" counter opens the hand-over screen', (tester) async {
    final router = await _pump(tester);
    await tester.tap(find.byKey(const Key('pp-hand')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.ready);
  });

  testWidgets('counter error shows a retry that reloads', (tester) async {
    var calls = 0;
    await _pump(
      tester,
      counts: () async {
        calls++;
        if (calls == 1) throw Exception('offline');
        return _counts;
      },
    );
    expect(find.byKey(const Key('retry')), findsOneWidget);
    await tester.tap(find.byKey(const Key('retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('retry')), findsNothing);
    expect(find.text('6 جاهز للإرسال'), findsOneWidget);
  });

  testWidgets('counters show a skeleton while loading', (tester) async {
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const HomePage())],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
          currentUserProvider.overrideWithValue(_user),
          statusCountsProvider.overrideWith(
            (ref) => Future<Map<DisplayStatus, int>>.delayed(
              const Duration(seconds: 5),
              () => _counts,
            ),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('fr'),
          supportedLocales: const [Locale('ar'), Locale('fr')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('skeleton')), findsWidgets);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pp-received')), findsOneWidget);
  });

  testWidgets('recent activity shows the last 5 lines and opens the ticket', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    for (var i = 0; i < 7; i++) {
      await db.collection('logs').add({
        'at': Timestamp.fromDate(DateTime(2026, 3, 1, 10, i)),
        'by': {'uid': 'u1', 'name': 'Karim Benali', 'role': 'agent'},
        'action': 'ticket.check',
        'entity': {'type': 'ticket', 'id': 't$i', 'label': 'R26-000$i-1'},
        'ticketIds': ['t$i'],
        'data': {'ok': true},
      });
    }
    final router = await _pump(tester, db: db);
    await tester.scrollUntilVisible(
      find.textContaining('R26-0006-1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('R26-0006-1'), findsOneWidget);
    expect(find.textContaining('R26-0002-1'), findsOneWidget);
    expect(find.textContaining('R26-0001-1'), findsNothing);
    await tester.tap(find.textContaining('R26-0006-1'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/ticket/t6');
  });

  testWidgets('pull to refresh reloads the counters', (tester) async {
    var calls = 0;
    await _pump(
      tester,
      counts: () async {
        calls++;
        return _counts;
      },
    );
    expect(calls, 1);
    await tester.fling(
      find.byKey(const Key('home-list')),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('Arabic is RTL', (tester) async {
    await _pump(tester);
    expect(
      Directionality.of(tester.element(find.byType(HomePage))),
      TextDirection.rtl,
    );
  });

  testWidgets('French is LTR', (tester) async {
    await _pump(tester, lang: 'fr');
    expect(
      Directionality.of(tester.element(find.byType(HomePage))),
      TextDirection.ltr,
    );
    expect(find.text('6 à envoyer'), findsOneWidget);
  });
}
