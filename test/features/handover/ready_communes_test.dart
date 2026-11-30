import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/features/handover/ready_page.dart';
import 'package:islah/features/handover/ready_pdf.dart';
import 'package:islah/l10n/app_localizations.dart';
import 'package:islah/l10n/app_localizations_ar.dart';
import 'package:islah/l10n/app_localizations_fr.dart';

import 'handover_test.dart' show pump, seedOrder, unit;

Map<String, dynamic> _cust(String id, String name, int wilaya, String commune) => {
      'id': id,
      'name': name,
      'phone': '0558471266',
      'hasWhatsapp': true,
      'wilaya': wilaya,
      'commune': commune,
    };

Future<void> _seed(FakeFirebaseFirestore db) async {
  await seedOrder(db,
      rid: 'r1',
      number: 'R26-0001',
      customer: _cust('c1', 'Kamel Touati', 16, 'Bab Ezzouar'),
      units: [unit('ready', 'AAA-1', shopCheck: 'ok')]);
  await seedOrder(db,
      rid: 'r2',
      number: 'R26-0002',
      customer: _cust('c2', 'Samir Haddad', 16, 'Kouba'),
      units: [unit('ready', 'BBB-2', shopCheck: 'ok'), unit('avoir', 'BBB-3')]);
  await seedOrder(db,
      rid: 'r3',
      number: 'R26-0003',
      customer: _cust('c3', 'Nadia Belkacem', 35, 'Boumerdès'),
      units: [unit('not_repaired', 'CCC-4')]);
}

Future<void> _pick(WidgetTester tester, List<String> tap, {bool clear = false}) async {
  await tester.tap(find.byKey(const Key('ready-communes')));
  await tester.pumpAndSettle();
  if (clear) await tester.tap(find.byKey(const Key('communes-clear')));
  for (final k in tap) {
    await tester.tap(find.byKey(Key('commune-$k')));
  }
  await tester.pump();
  await tester.tap(find.byKey(const Key('communes-apply')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('filters the list by one or several communes', (tester) async {
    await pump(tester, const ReadyPage(), seed: _seed, locale: const Locale('fr'));
    for (final r in ['r1', 'r2', 'r3']) {
      expect(find.byKey(Key('ready-$r')), findsOneWidget);
    }
    expect(find.text('Toutes les communes'), findsOneWidget);

    // The sheet lists the communes that have devices, by wilaya.
    await tester.tap(find.byKey(const Key('ready-communes')));
    await tester.pumpAndSettle();
    expect(find.text('Alger'), findsOneWidget);
    expect(find.byKey(const Key('commune-16|Bab Ezzouar')), findsOneWidget);
    expect(find.byKey(const Key('commune-16|Kouba')), findsOneWidget);
    expect(find.byKey(const Key('commune-35|Boumerdès')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // dismiss: nothing changes
    await tester.pumpAndSettle();

    // One commune.
    await _pick(tester, ['16|Kouba']);
    expect(find.byKey(const Key('ready-r1')), findsNothing);
    expect(find.byKey(const Key('ready-r2')), findsOneWidget);
    expect(find.byKey(const Key('ready-r3')), findsNothing);
    expect(
      find.descendant(of: find.byKey(const Key('ready-communes')), matching: find.text('Kouba')),
      findsOneWidget,
    );

    // Two communes in two wilayas.
    await _pick(tester, ['35|Boumerdès']);
    expect(find.byKey(const Key('ready-r1')), findsNothing);
    expect(find.byKey(const Key('ready-r2')), findsOneWidget);
    expect(find.byKey(const Key('ready-r3')), findsOneWidget);
    expect(find.text('2 communes'), findsOneWidget);

    // Clearing shows everything again.
    await _pick(tester, const [], clear: true);
    for (final r in ['r1', 'r2', 'r3']) {
      expect(find.byKey(Key('ready-$r')), findsOneWidget);
    }
  });

  test('builds a PDF of the selected orders in both languages', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Ticket t(String id, String rid, String commune, String status) => Ticket.fromMap(id, {
          'number': '$rid-1',
          'receptionId': rid,
          'receptionNumber': rid,
          'index': 1,
          'status': status,
          'missing': false,
          'customer': _cust('c$rid', 'كمال تواتي', 16, commune),
          'productRef': 'REF-$id',
          'photoIds': <String>[],
        });
    final groups = groupReady([
      t('a', 'R26-0001', 'Kouba', 'ready'),
      t('b', 'R26-0002', 'Bab Ezzouar', 'avoir'),
    ]);
    final assets = await loadReadyPdfAssets();
    final List<(AppLocalizations, String)> langs = [(AppLocalizationsAr(), 'ar'), (AppLocalizationsFr(), 'fr')];
    for (final (l, lang) in langs) {
      final bytes = await buildReadyPdf(
        groups: groups,
        l: l,
        lang: lang,
        now: DateTime(2026, 11, 30, 10),
        communes: const ['Kouba', 'Bab Ezzouar'],
        assets: assets,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    }
  });
}
