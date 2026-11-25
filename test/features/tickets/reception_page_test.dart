import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/widgets/ref_text.dart';
import 'package:islah/features/tickets/reception_page.dart';
import 'package:islah/features/tickets/widgets/ticket_row.dart';
import 'package:islah/l10n/app_localizations.dart';

Map<String, dynamic> _ticket(
  int i,
  String ref,
  String status, {
  bool missing = false,
}) => {
  'number': 'R26-0052-$i',
  'receptionId': 'r1',
  'receptionNumber': 'R26-0052',
  'index': i,
  'status': status,
  'missing': missing,
  'customer': {
    'id': 'c1',
    'name': 'Kamel Touati',
    'phone': '0558471266',
    'hasWhatsapp': true,
    'wilaya': 16,
    'commune': 'Bab Ezzouar',
  },
  'productRef': ref,
  'fault': 'عطب $i',
  'photoIds': <String>[],
  'receivedAt': Timestamp.fromDate(DateTime(2026, 3, 1)),
  'cycles': <Map<String, dynamic>>[],
};

Future<void> _pump(
  WidgetTester tester, {
  bool seed = true,
  String id = 'r1',
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  if (seed) {
    await db.collection(Col.receptions).doc('r1').set({
      'number': 'R26-0052',
      'customer': {
        'id': 'c1',
        'name': 'Kamel Touati',
        'phone': '0558471266',
        'hasWhatsapp': true,
        'wilaya': 16,
        'commune': 'Bab Ezzouar',
      },
      'lines': [
        {'ref': 'DCD-771', 'qty': 2},
        {'ref': 'GA-400', 'qty': 1},
      ],
      'ticketIds': ['t1', 't2', 't3'],
      'counts': {'received': 1, 'at_soficlef': 2, 'missing': 1},
      'createdAt': Timestamp.fromDate(DateTime(2026, 3, 1, 9, 30)),
      'createdBy': 'u1',
    });
    // Stored out of order on purpose: grouping follows the reception lines.
    await db
        .collection(Col.tickets)
        .doc('t3')
        .set(_ticket(3, 'GA-400', 'received'));
    await db
        .collection(Col.tickets)
        .doc('t1')
        .set(_ticket(1, 'DCD-771', 'at_soficlef', missing: true));
    await db
        .collection(Col.tickets)
        .doc('t2')
        .set(_ticket(2, 'DCD-771', 'at_soficlef'));
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [firestoreProvider.overrideWithValue(db)],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: ReceptionPage(receptionId: id),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('groups devices by reference in line order, one row per device', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('group-DCD-771')), findsOneWidget);
    expect(find.byKey(const Key('group-GA-400')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('group-DCD-771'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('group-GA-400'))).dy),
    );
    expect(find.text('×2'), findsOneWidget);
    expect(find.text('×1'), findsOneWidget);
    for (final id in ['t1', 't2', 't3']) {
      expect(find.byKey(Key('row-$id')), findsOneWidget);
    }
    // t1 before t2 (label order), both above t3.
    expect(
      tester.getTopLeft(find.byKey(const Key('row-t1'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('row-t2'))).dy),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('row-t2'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('row-t3'))).dy),
    );
  });

  testWidgets('counts per status, missing apart and also inside at_soficlef', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('count-received')), findsOneWidget);
    expect(find.byKey(const Key('count-atSoficlef')), findsOneWidget);
    expect(find.byKey(const Key('count-missing')), findsOneWidget);
    expect(find.byKey(const Key('count-ready')), findsNothing);
    expect(find.text('عند SOFICLEF 2'), findsOneWidget);
    expect(find.text('لم يصل 1'), findsOneWidget);
  });

  testWidgets('header: number LTR, customer card, no bulk buttons', (
    tester,
  ) async {
    await _pump(tester);
    final title = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(RefText),
    );
    expect(
      Directionality.of(
        tester.element(
          find.descendant(of: title, matching: find.text('R26-0052')),
        ),
      ),
      TextDirection.ltr,
    );
    expect(
      Directionality.of(tester.element(find.byType(ReceptionPage))),
      TextDirection.rtl,
    );
    expect(find.byKey(const Key('customer-card')), findsOneWidget);
    expect(find.byType(TicketRow), findsNWidgets(3)); // the shared device row
    final card = find.byKey(const Key('customer-card'));
    expect(find.descendant(of: card, matching: find.text('Kamel Touati')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('0558 47 12 66')), findsOneWidget);
    // The commune is shown in Arabic in the Arabic UI.
    expect(find.descendant(of: card, matching: find.textContaining('باب الزوار')), findsOneWidget);
    expect(find.text('اتصال'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget); // WhatsApp only
  });

  testWidgets('unknown reception shows the not found state', (tester) async {
    await _pump(tester, seed: false);
    expect(find.byKey(const Key('reception-missing')), findsOneWidget);
  });
}
