import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/search_index.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/features/customers/customer_edit_page.dart';
import 'package:islah/features/customers/customer_page.dart';
import 'package:islah/features/customers/customers_page.dart';
import 'package:islah/l10n/app_localizations.dart';

Future<void> _customer(
  FakeFirebaseFirestore db,
  String id,
  String name,
  String phone,
  int w,
  String commune, {
  int count = 1,
  bool wa = true,
}) {
  return db.collection('customers').doc(id).set({
    'name': name,
    'phone': phone,
    'hasWhatsapp': wa,
    'wilaya': w,
    'commune': commune,
    'receptionCount': count,
    'search': customerTokens(name: name, phone: phone, commune: commune),
  });
}

Future<void> _ticket(
  FakeFirebaseFirestore db,
  String id,
  String cust,
  String rec,
  int idx,
  String status,
  DateTime at,
) {
  return db.collection('tickets').doc(id).set({
    'number': '$rec-$idx',
    'receptionId': rec,
    'receptionNumber': rec,
    'index': idx,
    'status': status,
    'missing': false,
    'customer': {
      'id': cust,
      'name': 'x',
      'phone': '0',
      'hasWhatsapp': false,
      'wilaya': 16,
      'commune': 'Hydra',
    },
    'productRef': 'REF$id',
    'receivedAt': Timestamp.fromDate(at),
  });
}

Future<FakeFirebaseFirestore> _pump(
  WidgetTester tester,
  Widget page, {
  String lang = 'fr',
}) async {
  final db = FakeFirebaseFirestore();
  await _customer(
    db,
    'c1',
    'Samir Haddad',
    '0558471266',
    16,
    'Hydra',
    count: 3,
  );
  await _customer(
    db,
    'c2',
    'Leila Boudiaf',
    '0661000111',
    35,
    'Boumerdès',
    wa: false,
  );
  await _ticket(
    db,
    't1',
    'c1',
    'R26-0001',
    1,
    'received',
    DateTime(2026, 1, 1),
  );
  await _ticket(db, 't2', 'c1', 'R26-0002', 1, 'ready', DateTime(2026, 3, 1));
  await _ticket(
    db,
    't3',
    'c2',
    'R26-0003',
    1,
    'received',
    DateTime(2026, 2, 1),
  );
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(
        path: '/ticket/:id',
        builder: (_, s) =>
            Scaffold(body: Text('TICKET-${s.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        currentUserProvider.overrideWithValue(
          const AppUser(uid: 'u1', displayName: 'Karim', username: 'karim', phone: '', role: UserRole.agent),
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
  return db;
}

void main() {
  testWidgets('lists customers with phone, commune and count', (tester) async {
    await _pump(tester, const CustomersPage());
    expect(find.text('Samir Haddad'), findsOneWidget);
    expect(find.text('0558 47 12 66'), findsOneWidget);
    expect(find.textContaining('Hydra (16)'), findsOneWidget);
    expect(find.text('3 réc.'), findsOneWidget);
    expect(find.text('Leila Boudiaf'), findsOneWidget);
  });

  testWidgets('wilaya chips filter', (tester) async {
    await _pump(tester, const CustomersPage());
    await tester.tap(find.byKey(const Key('cl-chip-35')));
    await tester.pumpAndSettle();
    expect(find.text('Samir Haddad'), findsNothing);
    expect(find.text('Leila Boudiaf'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cl-chip-all')));
    await tester.pumpAndSettle();
    expect(find.text('Samir Haddad'), findsOneWidget);
  });

  testWidgets('search is debounced and filters', (tester) async {
    await _pump(tester, const CustomersPage());
    await tester.enterText(find.byKey(const Key('cl-search')), 'samir');
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.text('Leila Boudiaf'),
      findsOneWidget,
      reason: 'not applied before the debounce',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Leila Boudiaf'), findsNothing);
    expect(find.text('Samir Haddad'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cl-search')), 'zzzzz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Aucun résultat'), findsOneWidget);
  });

  testWidgets('Arabic: RTL, Arabic commune name', (tester) async {
    await _pump(tester, const CustomersPage(), lang: 'ar');
    expect(
      Directionality.of(tester.element(find.byKey(const Key('cl-search')))),
      TextDirection.rtl,
    );
    expect(find.textContaining('حيدرة (16)'), findsOneWidget);
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    expect(find.text(ar.custReceptions(3)), findsOneWidget);
  });

  testWidgets(
    'customer page: identity, devices newest first, tap opens ticket',
    (tester) async {
      await _pump(tester, const CustomerPage(customerId: 'c1'));
      expect(find.byKey(const Key('customer-name')), findsOneWidget);
      expect(find.text('Appeler'), findsOneWidget);
      expect(find.byKey(const Key('ticket-t1')), findsOneWidget);
      expect(
        find.byKey(const Key('ticket-t3')),
        findsNothing,
        reason: 'other customer',
      );
      final y2 = tester.getTopLeft(find.byKey(const Key('ticket-t2'))).dy;
      final y1 = tester.getTopLeft(find.byKey(const Key('ticket-t1'))).dy;
      expect(y2, lessThan(y1));
      await tester.tap(find.byKey(const Key('ticket-t1')));
      await tester.pumpAndSettle();
      expect(find.text('TICKET-t1'), findsOneWidget);
    },
  );

  testWidgets('Arabic-Indic digits typed in the search become 0-9', (tester) async {
    await _pump(tester, const CustomersPage());
    await tester.enterText(find.byKey(const Key('cl-search')), '٠٥٥٨');
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('cl-search'))).controller!.text, '0558');
    await tester.pump(const Duration(milliseconds: 400));
  });
  testWidgets('customer page has an edit button', (tester) async {
    await _pump(tester, const CustomerPage(customerId: 'c1'));
    expect(find.byKey(const Key('customer-edit')), findsOneWidget);
  });

  testWidgets('edit: prefilled, saving corrects the customer and their devices', (tester) async {
    final db = await _pump(tester, const CustomerEditPage(customerId: 'c1'));
    expect(find.text('Modifier le client'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Samir Haddad'), findsOneWidget);
    expect(find.widgetWithText(TextField, '0558471266'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('ce-name')), 'Samir Hadded');
    await tester.enterText(find.byKey(const Key('ce-phone')), '0770123456');
    await tester.tap(find.byKey(const Key('ce-save')));
    await tester.pumpAndSettle();

    final c = (await db.collection('customers').doc('c1').get()).data()!;
    expect(c['name'], 'Samir Hadded');
    expect(c['phone'], '0770123456');
    final t = (await db.collection('tickets').doc('t1').get()).data()!;
    expect(t['customer']['name'], 'Samir Hadded');
    expect(t['customer']['phone'], '0770123456');
    final other = (await db.collection('tickets').doc('t3').get()).data()!;
    expect(other['customer']['name'], 'x');
    final logs = await db.collection('logs').get();
    expect(logs.docs.single.data()['action'], 'customer.update');
    expect(find.text('Enregistré'), findsOneWidget);
  });

  testWidgets('edit: required fields and a phone that belongs to someone else', (tester) async {
    final db = await _pump(tester, const CustomerEditPage(customerId: 'c1'));
    await db.collection('customerPhones').doc('0661000111').set({'customerId': 'c2'});

    await tester.enterText(find.byKey(const Key('ce-name')), ' ');
    await tester.enterText(find.byKey(const Key('ce-phone')), '0661');
    await tester.tap(find.byKey(const Key('ce-save')));
    await tester.pumpAndSettle();
    expect(find.text('Complétez les champs requis'), findsNWidgets(2));

    await tester.enterText(find.byKey(const Key('ce-name')), 'Samir');
    await tester.enterText(find.byKey(const Key('ce-phone')), '0661000111');
    await tester.pumpAndSettle();
    expect(find.text('Numéro déjà connu : Leila Boudiaf'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ce-save')));
    await tester.pumpAndSettle();
    expect((await db.collection('customers').doc('c1').get()).data()!['name'], 'Samir Haddad');
    expect((await db.collection('logs').get()).docs, isEmpty);
  });

  testWidgets('edit: changing the wilaya asks for a commune of that wilaya', (tester) async {
    final db = await _pump(tester, const CustomerEditPage(customerId: 'c1'));
    await tester.tap(find.textContaining('35 ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ce-save')));
    await tester.pumpAndSettle();
    expect(find.text('Complétez les champs requis'), findsOneWidget);
    expect((await db.collection('logs').get()).docs, isEmpty);
  });
}
