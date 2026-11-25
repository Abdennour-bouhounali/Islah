import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/features/tickets/receipt_page.dart';
import 'package:islah/l10n/app_localizations.dart';

Future<List<Uri>> _pump(
  WidgetTester tester, {
  String lang = 'ar',
  bool wa = true,
}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  final customer = {
    'id': 'c1',
    'name': 'Kamel Touati',
    'phone': '0558471266',
    'hasWhatsapp': wa,
    'wilaya': 16,
    'commune': 'El Harrach',
  };
  final ids = <String>[];
  var n = 0;
  Future<void> add(String ref) async {
    n++;
    ids.add('t$n');
    await db.collection(Col.tickets).doc('t$n').set({
      'number': 'R26-0052-$n',
      'receptionId': 'rec1',
      'receptionNumber': 'R26-0052',
      'index': n,
      'status': 'received',
      'customer': customer,
      'productRef': ref,
    });
  }

  for (var i = 0; i < 5; i++) {
    await add('DCD-771');
  }
  for (var i = 0; i < 2; i++) {
    await add('DCD-791');
  }
  await db.collection(Col.receptions).doc('rec1').set({
    'number': 'R26-0052',
    'customer': customer,
    'lines': [
      {'ref': 'DCD-771', 'qty': 5, 'photoIds': []},
      {'ref': 'DCD-791', 'qty': 2, 'photoIds': []},
    ],
    'ticketIds': ids,
    'counts': {'received': 7},
    'createdAt': Timestamp.fromDate(DateTime(2026, 11, 24)),
    'createdBy': 'u1',
  });

  final launched = <Uri>[];
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const ReceiptPage(receptionId: 'rec1'),
      ),
      GoRoute(
        path: '/ticket/:id',
        builder: (_, s) => Text('TICKET ${s.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/reception/new',
        builder: (_, _) => const Text('NEW FORM'),
      ),
      GoRoute(path: '/home', builder: (_, _) => const Text('HOME')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        receiptLauncherProvider.overrideWithValue((u) async {
          launched.add(u);
          return true;
        }),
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
  return launched;
}

void main() {
  testWidgets('groups ticket numbers by reference', (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('reception-number')), findsOneWidget);
    expect(find.text('R26-0052'), findsOneWidget);
    expect(find.text('× 5 → -1 … -5'), findsOneWidget);
    expect(find.text('× 2 → -6 … -7'), findsOneWidget);
    for (var i = 1; i <= 7; i++) {
      expect(find.text('R26-0052-$i'), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('ticket-t3')));
    await tester.pumpAndSettle();
    expect(find.text('TICKET t3'), findsOneWidget);
  });

  testWidgets(
    'WhatsApp button opens wa.me with the receipt message (Arabic, RTL)',
    (tester) async {
      final launched = await _pump(tester);
      expect(
        Directionality.of(tester.element(find.byType(ReceiptPage))),
        TextDirection.rtl,
      );
      await tester.tap(find.byKey(const Key('send-whatsapp')));
      await tester.pump();
      expect(launched, hasLength(1));
      final u = launched.single;
      expect(u.host, 'wa.me');
      expect(u.path, '/213558471266');
      expect(u.queryParameters['text'], contains('R26-0052'));
      expect(u.queryParameters['text'], contains('• DCD-771 ×5'));
      expect(u.queryParameters['text'], contains('24/11/2026'));
    },
  );

  testWidgets('French, no WhatsApp button without hasWhatsapp', (tester) async {
    await _pump(tester, lang: 'fr', wa: false);
    expect(
      Directionality.of(tester.element(find.byType(ReceiptPage))),
      TextDirection.ltr,
    );
    expect(find.byKey(const Key('send-whatsapp')), findsNothing);
    expect(find.text('Réception enregistrée'), findsOneWidget);
    await tester.tap(find.byKey(const Key('new-reception')));
    await tester.pumpAndSettle();
    expect(find.text('NEW FORM'), findsOneWidget);
  });
}
