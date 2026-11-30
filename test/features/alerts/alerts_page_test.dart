import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/offline_write.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/core/widgets/offline_banner.dart';
import 'package:islah/features/alerts/alerts_page.dart';
import 'package:islah/l10n/app_localizations.dart';

final _now = DateTime(2026, 10, 20, 9);

Future<void> _ticket(
  FakeFirebaseFirestore db,
  String id, {
  required String status,
  bool missing = false,
  DateTime? sentAt,
  DateTime? returnedAt,
}) =>
    db.collection(Col.tickets).doc(id).set({
      'number': 'R26-0052-$id',
      'receptionId': 'r1',
      'receptionNumber': 'R26-0052',
      'index': 1,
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
      'productRef': 'DCD-771',
      'photoIds': <String>[],
      'receivedAt': Timestamp.fromDate(DateTime(2026, 9, 1)),
      'cycles': [
        if (sentAt != null)
          {
            'n': 1,
            'bonNumber': 'B-1187',
            'sentAt': Timestamp.fromDate(sentAt),
            'returnedAt': returnedAt == null ? null : Timestamp.fromDate(returnedAt),
          },
      ],
      'currentBon': sentAt == null ? null : 'B-1187',
    });

Future<FakeFirebaseFirestore> _pump(
  WidgetTester tester,
  Widget home, {
  required Future<void> Function(FakeFirebaseFirestore db) seed,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  await seed(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => _now),
        ...overrides,
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  testWidgets('one group per reason, with its count and what to do next', (tester) async {
    await _pump(tester, const AlertsPage(), seed: (db) async {
      await db.collection(Col.shipments).doc('B-1187').set({
        'bonNumber': 'B-1187',
        'date': Timestamp.fromDate(DateTime(2026, 9, 2)),
        'agent': {'id': 'a1', 'firstName': 'Rachid', 'lastName': 'Belkacem', 'phone': '0661223344'},
        'lines': <Map<String, dynamic>>[],
        'ticketIds': ['missing'],
        'unitCount': 1,
        'returnedCount': 0,
        'status': 'open',
        'createdAt': Timestamp.fromDate(DateTime(2026, 9, 2)),
        'createdBy': 'u1',
      });
      await _ticket(db, 'missing', status: 'at_soficlef', missing: true, sentAt: DateTime(2026, 9, 2));
      await _ticket(db, 'hg', status: 'hg', sentAt: DateTime(2026, 9, 2), returnedAt: DateTime(2026, 10, 1));
      await _ticket(db, 'late1', status: 'at_soficlef', sentAt: DateTime(2026, 10, 1));
      await _ticket(db, 'late2', status: 'at_soficlef', sentAt: DateTime(2026, 9, 20));
      await _ticket(db, 'ontime', status: 'at_soficlef', sentAt: DateTime(2026, 10, 15));
      await _ticket(db, 'unc', status: 'ready', sentAt: DateTime(2026, 9, 2), returnedAt: DateTime(2026, 10, 10));
      await _ticket(db, 'received', status: 'received');
    });

    expect(find.byKey(const Key('alerts-missing')), findsOneWidget);
    expect(find.byKey(const Key('alerts-hg')), findsOneWidget);
    expect(find.byKey(const Key('alerts-late')), findsOneWidget);
    expect(find.byKey(const Key('alerts-unc')), findsOneWidget);
    expect(find.byKey(const Key('alerts-resend')), findsNothing);
    expect(find.text('عند SOFICLEF منذ أكثر من 14 يومًا'), findsOneWidget);

    // Late: longest away first; on-time and received devices are not listed.
    final late2 = tester.getTopLeft(find.byKey(const Key('alert-late-late2'))).dy;
    final late1 = tester.getTopLeft(find.byKey(const Key('alert-late-late1'))).dy;
    expect(late2, lessThan(late1));
    expect(find.byKey(const Key('alert-late-ontime')), findsNothing);
    expect(find.textContaining('منذ 30 يومًا', findRichText: true), findsOneWidget);
    expect(find.text('N° B-1187'), findsNWidgets(2));

    // NO LIVRE: who to claim it from.
    expect(find.text('Rachid Belkacem'), findsOneWidget);
    expect(find.text('0661 22 33 44'), findsOneWidget);
    // H.G and uncollected: the customer's phone.
    expect(find.text('0558 47 12 66'), findsNWidgets(2));
  });

  testWidgets('nothing to follow up', (tester) async {
    await _pump(tester, const AlertsPage(), seed: (db) => _ticket(db, 'x', status: 'received'));
    expect(find.byKey(const Key('alerts-empty')), findsOneWidget);
    expect(find.text('لا شيء يتطلب المتابعة'), findsOneWidget);
  });

  group('offline banner', () {
    testWidgets('hidden while online with nothing queued', (tester) async {
      await _pump(tester, const Scaffold(body: OfflineBanner()), seed: (_) async {}, overrides: [
        onlineProvider.overrideWith((ref) => Stream.value(true)),
      ]);
      expect(find.byKey(const Key('offline-banner')), findsNothing);
    });

    testWidgets('offline: says the work is kept, and how much is waiting', (tester) async {
      final monitor = SyncMonitor();
      final sent = Completer<void>();
      await _pump(tester, const Scaffold(body: OfflineBanner()), seed: (_) async {}, overrides: [
        onlineProvider.overrideWith((ref) => Stream.value(false)),
        syncMonitorProvider.overrideWithValue(monitor),
      ]);
      expect(find.textContaining('بدون اتصال'), findsOneWidget);
      expect(find.byKey(const Key('offline-pending')), findsNothing);

      monitor.track(sent.future);
      await tester.pumpAndSettle();
      expect(find.text('عملية واحدة في انتظار الإرسال'), findsOneWidget);

      sent.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offline-pending')), findsNothing);
    });
  });

  test('offline counts fall back to the devices in flight held on the phone', () async {
    final db = FakeFirebaseFirestore();
    await _ticket(db, 'a', status: 'received');
    await _ticket(db, 'b', status: 'at_soficlef', missing: true, sentAt: DateTime(2026, 10, 1));
    await _ticket(db, 'c', status: 'ready', sentAt: DateTime(2026, 10, 1), returnedAt: DateTime(2026, 10, 10));
    await _ticket(db, 'd', status: 'delivered', sentAt: DateTime(2026, 10, 1), returnedAt: DateTime(2026, 10, 10));
    final container = ProviderContainer(overrides: [firestoreProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    container.listen(activeTicketsProvider, (_, _) {});
    final active = await container.read(activeTicketsProvider.future);
    expect([for (final t in active) t.id], unorderedEquals(['a', 'b', 'c']));
    final hand = container.read(handoverTicketsProvider).value!;
    expect([for (final t in hand) t.display], [DisplayStatus.ready]);
  });
}
