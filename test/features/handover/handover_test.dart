import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/features/handover/handover_actions.dart';
import 'package:islah/features/handover/handover_sheets.dart';
import 'package:islah/features/handover/ready_page.dart';
import 'package:islah/features/tickets/ticket_page.dart';
import 'package:islah/l10n/app_localizations.dart';
import 'package:islah/l10n/app_localizations_ar.dart';
import 'package:islah/l10n/app_localizations_fr.dart';

const _actor = Actor(uid: 'u1', name: 'Yacine Meziane', role: UserRole.agent);
final _now = DateTime(2026, 10, 20, 9);

Map<String, dynamic> _customer({String id = 'c1', String name = 'Kamel Touati', bool wa = true}) => {
      'id': id,
      'name': name,
      'phone': '0558471266',
      'hasWhatsapp': wa,
      'wilaya': 16,
      'commune': 'Bab Ezzouar',
    };

/// One reception document with its counters, and its tickets.
Future<void> seedOrder(
  FakeFirebaseFirestore db, {
  String rid = 'r1',
  String number = 'R26-0052',
  required List<({String status, String ref, String? shopCheck})> units,
  Map<String, dynamic>? customer,
  DateTime? returnedAt,
  DateTime? notifiedAt,
}) async {
  final cust = customer ?? _customer();
  final counts = <String, int>{};
  for (final u in units) {
    counts[u.status] = (counts[u.status] ?? 0) + 1;
  }
  final ids = [for (var i = 1; i <= units.length; i++) '$rid-$i'];
  await db.collection(Col.receptions).doc(rid).set({
    'number': number,
    'customer': cust,
    'lines': <Map<String, dynamic>>[],
    'ticketIds': ids,
    'counts': counts,
    'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
    'createdBy': 'u1',
  });
  for (var i = 0; i < units.length; i++) {
    await db.collection(Col.tickets).doc(ids[i]).set({
      'number': '$number-${i + 1}',
      'receptionId': rid,
      'receptionNumber': number,
      'index': i + 1,
      'status': units[i].status,
      'missing': false,
      'customer': cust,
      'productRef': units[i].ref,
      'photoIds': <String>[],
      'receivedAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      'cycles': [
        {
          'n': 1,
          'bonNumber': 'B-1',
          'sentAt': Timestamp.fromDate(DateTime(2026, 10, 2)),
          'returnedAt': Timestamp.fromDate(returnedAt ?? DateTime(2026, 10, 18)),
        },
      ],
      'shopCheck': units[i].shopCheck,
      'notifiedAt': notifiedAt == null ? null : Timestamp.fromDate(notifiedAt),
      'updatedAt': Timestamp.fromDate(DateTime(2026, 10, 18)),
    });
  }
}

({String status, String ref, String? shopCheck}) unit(String status, String ref, {String? shopCheck}) =>
    (status: status, ref: ref, shopCheck: shopCheck);

Future<({FakeFirebaseFirestore db, List<Uri> launched})> pump(
  WidgetTester tester,
  Widget home, {
  required Future<void> Function(FakeFirebaseFirestore db) seed,
  Locale locale = const Locale('ar'),
  bool launchOk = true,
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  await seed(db);
  final launched = <Uri>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        actorProvider.overrideWithValue(_actor),
        currentUserProvider.overrideWithValue(null),
        clockProvider.overrideWithValue(() => _now),
        externalLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return launchOk;
        }),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db: db, launched: launched);
}

Future<Ticket> _ticket(FakeFirebaseFirestore db, String id) async =>
    Ticket.fromMap(id, (await db.collection(Col.tickets).doc(id).get()).data()!);

Future<List<LogEntry>> _logs(FakeFirebaseFirestore db, String action) async {
  final q = await db.collection(Col.logs).where('action', isEqualTo: action).get();
  return [for (final d in q.docs) LogEntry.fromMap(d.id, d.data())];
}

void main() {
  group('notifyMessage', () {
    Ticket t(String id, String status, String ref) => Ticket.fromMap(id, {
          'number': 'R26-0052-$id',
          'receptionId': 'r1',
          'receptionNumber': 'R26-0052',
          'index': 1,
          'status': status,
          'missing': false,
          'customer': _customer(),
          'productRef': ref,
        });

    test('one line per reference and outcome, grouped, in Arabic', () {
      final msg = notifyMessage(AppLocalizationsAr(), [
        t('1', 'ready', 'DCD-771'),
        t('2', 'ready', 'DCD-771'),
        t('3', 'hg', 'DGA-454'),
      ]);
      expect(
        msg,
        'السلام عليكم Kamel، بخصوص الطلبية R26-0052:\n'
        '• DCD-771 ×2 : تم تصليحه\n'
        '• DGA-454 : خارج الضمان، نحتاج موافقتكم\n'
        'يمكنكم المرور إلى المحل. شكرًا.',
      );
    });

    test('in French', () {
      final msg = notifyMessage(AppLocalizationsFr(), [t('1', 'exchange', 'DCD-771')]);
      expect(msg, startsWith('Bonjour Kamel, concernant la réception R26-0052 :\n• DCD-771 : échangé contre un neuf\n'));
    });
  });

  group('ready page', () {
    Future<void> seed(FakeFirebaseFirestore db) async {
      await seedOrder(db, units: [
        unit('ready', 'DCD-771', shopCheck: 'ok'),
        unit('ready', 'DCD-771'),
        unit('hg', 'DGA-454'),
        unit('at_soficlef', 'DCF-880'),
      ]);
      await seedOrder(
        db,
        rid: 'r2',
        number: 'R26-0040',
        customer: _customer(id: 'c2', name: 'Fatima Zerrouki', wa: false),
        units: [unit('avoir', 'DWE-402')],
        returnedAt: DateTime(2026, 10, 5),
        notifiedAt: DateTime(2026, 10, 6),
      );
    }

    testWidgets('groups by order, longest wait first, with counts on the chips', (tester) async {
      await pump(tester, const ReadyPage(), seed: seed);

      // 4 devices wait (the one at SOFICLEF does not).
      expect(find.text('الكل 4'), findsOneWidget);
      expect(find.text('مُصلَّحة/بديلة 2'), findsOneWidget);
      expect(find.text('غير مُصلَّحة/H.G 1'), findsOneWidget);
      expect(find.text('أفوار 1'), findsOneWidget);

      final r2 = tester.getTopLeft(find.byKey(const Key('ready-r2'))).dy;
      final r1 = tester.getTopLeft(find.byKey(const Key('ready-r1'))).dy;
      expect(r2, lessThan(r1), reason: 'R26-0040 has been waiting since 5 October');

      expect(find.byKey(const Key('ready-notified-r2')), findsOneWidget);
      expect(find.byKey(const Key('ready-notified-r1')), findsNothing);
      expect(find.text('لم يُجرَّب'), findsOneWidget); // only the untested `ready`
      expect(find.text('ينتظر منذ 15 يومًا'), findsOneWidget);
      expect(find.text('ينتظر منذ يومين'), findsOneWidget);
      expect(find.text('تسليم (3)'), findsOneWidget);
      expect(find.byKey(const Key('ready-unit-r1-4')), findsNothing);
    });

    testWidgets('a filter keeps only the matching devices of each order', (tester) async {
      await pump(tester, const ReadyPage(), seed: seed);
      await tester.tap(find.byKey(const Key('chip-nrep')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ready-r2')), findsNothing);
      expect(find.byKey(const Key('ready-unit-r1-3')), findsOneWidget);
      expect(find.byKey(const Key('ready-unit-r1-1')), findsNothing);
      expect(find.text('تسليم (1)'), findsOneWidget);
    });

    testWidgets('notify by WhatsApp opens the chat with the message and records it', (tester) async {
      final r = await pump(tester, const ReadyPage(), seed: seed);
      await tester.tap(find.byKey(const Key('ready-notify-r1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notify-message')), findsOneWidget);
      expect(find.textContaining('• DCD-771 ×2 : تم تصليحه'), findsOneWidget);

      await tester.tap(find.byKey(const Key('notify-wa')));
      await tester.pumpAndSettle();

      final uri = r.launched.single;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/213558471266');
      expect(uri.queryParameters['text'], contains('R26-0052'));
      for (final id in ['r1-1', 'r1-2', 'r1-3']) {
        expect((await _ticket(r.db, id)).notifiedVia, 'whatsapp');
      }
      expect((await _ticket(r.db, 'r1-4')).notifiedVia, isNull);
      final log = (await _logs(r.db, LogAction.ticketNotify)).single;
      expect(log.by.uid, 'u1');
      expect(log.ticketIds, ['r1-1', 'r1-2', 'r1-3']);
      expect(find.text('تم الحفظ'), findsOneWidget);
      expect(find.byKey(const Key('ready-notified-r1')), findsOneWidget);
    });

    testWidgets('WhatsApp that cannot be opened records nothing', (tester) async {
      final r = await pump(tester, const ReadyPage(), seed: seed, launchOk: false);
      await tester.tap(find.byKey(const Key('ready-notify-r1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('notify-wa')));
      await tester.pumpAndSettle();
      expect(await _logs(r.db, LogAction.ticketNotify), isEmpty);
      expect(find.text('حدث خطأ، حاول مجددًا'), findsOneWidget);
    });

    testWidgets('a customer without WhatsApp is only notified by phone', (tester) async {
      final r = await pump(tester, const ReadyPage(), seed: seed);
      await tester.tap(find.byKey(const Key('ready-notify-r2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notify-wa')), findsNothing);
      await tester.tap(find.byKey(const Key('notify-phone')));
      await tester.pumpAndSettle();
      expect(r.launched, isEmpty);
      expect((await _ticket(r.db, 'r2-1')).notifiedVia, 'phone');
    });

    testWidgets('deliver: untick what stays, choose the mode, name the receiver', (tester) async {
      final r = await pump(tester, const ReadyPage(), seed: seed);
      await tester.tap(find.byKey(const Key('ready-deliver-r1')));
      await tester.pumpAndSettle();
      expect(find.text('تأكيد تسليم 3 أجهزة'), findsOneWidget);

      await tester.tap(find.byKey(const Key('deliver-unit-r1-3'))); // the H.G one stays
      await tester.pumpAndSettle();
      expect(find.text('تأكيد تسليم جهازين'), findsOneWidget);
      await tester.tap(find.text('بالإرسال'));
      await tester.enterText(find.byKey(const Key('deliver-to')), ' Lyes Kaci ');
      await tester.enterText(find.byKey(const Key('deliver-note')), 'Yalidine');
      await tester.tap(find.byKey(const Key('deliver-confirm')));
      await tester.pumpAndSettle();

      for (final id in ['r1-1', 'r1-2']) {
        final t = await _ticket(r.db, id);
        expect(t.status.wire, 'delivered');
        expect(t.delivery!['to'], 'Lyes Kaci');
        expect(t.delivery!['mode'], 'shipped');
        expect(t.delivery!['note'], 'Yalidine');
      }
      expect((await _ticket(r.db, 'r1-3')).status.wire, 'hg');
      final counts = (await r.db.collection(Col.receptions).doc('r1').get()).data()!['counts'] as Map;
      expect(counts['delivered'], 2);
      expect(counts['ready'], 0);
      expect(find.text('سُلِّم جهازان'), findsOneWidget);
      // The list is live: only the H.G device still waits.
      expect(find.byKey(const Key('ready-unit-r1-1')), findsNothing);
      expect(find.text('تسليم (1)'), findsNWidgets(2));
    });

    testWidgets('nothing ticked: the confirm button is disabled', (tester) async {
      final r = await pump(tester, const ReadyPage(), seed: seed);
      await tester.tap(find.byKey(const Key('ready-deliver-r2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('deliver-unit-r2-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('deliver-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('deliver-confirm')), findsOneWidget);
      expect((await _ticket(r.db, 'r2-1')).status.wire, 'avoir');
    });

    testWidgets('empty list', (tester) async {
      await pump(tester, const ReadyPage(), seed: (_) async {});
      expect(find.byKey(const Key('ready-empty')), findsOneWidget);
    });

    testWidgets('French, left to right', (tester) async {
      await pump(tester, const ReadyPage(), seed: seed, locale: const Locale('fr'));
      expect(find.text('À remettre'), findsOneWidget);
      expect(find.text('attend depuis 2 jours'), findsOneWidget);
      expect(find.text('Remettre (3)'), findsOneWidget);
    });
  });

  group('ticket page', () {
    testWidgets('ready and tested: notify + deliver', (tester) async {
      final r = await pump(
        tester,
        const TicketPage(ticketId: 'r1-1'),
        seed: (db) => seedOrder(db, units: [unit('ready', 'DCD-771', shopCheck: 'ok')]),
      );
      expect(find.byKey(const Key('act-notify')), findsOneWidget);
      await tester.tap(find.byKey(const Key('act-deliver')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('deliver-confirm')));
      await tester.pumpAndSettle();
      final t = await _ticket(r.db, 'r1-1');
      expect(t.status.wire, 'delivered');
      expect(t.delivery!['to'], 'Kamel Touati'); // the customer by default
      expect(t.outcome!.wire, 'ready');
      // The page follows: the only action left is "brought back".
      expect(find.byKey(const Key('act-reopen')), findsOneWidget);
      expect(find.byKey(const Key('act-deliver')), findsNothing);
    });

    testWidgets('not repaired: send again or give back', (tester) async {
      await pump(
        tester,
        const TicketPage(ticketId: 'r1-1'),
        seed: (db) => seedOrder(db, units: [unit('not_repaired', 'DCD-771')]),
      );
      expect(find.byKey(const Key('act-resend')), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'إرجاع للزبون'), findsOneWidget);
    });

    testWidgets('the WhatsApp button of a waiting device opens the notify sheet', (tester) async {
      await pump(
        tester,
        const TicketPage(ticketId: 'r1-1'),
        seed: (db) => seedOrder(db, units: [unit('hg', 'DCD-771')]),
      );
      await tester.tap(find.byKey(const Key('customer-wa')));
      await tester.pumpAndSettle();
      expect(find.textContaining('خارج الضمان، نحتاج موافقتكم'), findsOneWidget);
    });

    testWidgets('delivered: reopen needs a reason, then the file is to send again', (tester) async {
      final r = await pump(
        tester,
        const TicketPage(ticketId: 'r1-1'),
        seed: (db) => seedOrder(db, units: [unit('delivered', 'DCD-771')]),
      );
      await tester.tap(find.byKey(const Key('act-reopen')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet-confirm')));
      await tester.pumpAndSettle();
      expect((await _ticket(r.db, 'r1-1')).status.wire, 'delivered');

      await tester.enterText(find.byKey(const Key('sheet-note')), 'يتوقف بعد دقيقة');
      await tester.tap(find.byKey(const Key('sheet-confirm')));
      await tester.pumpAndSettle();
      expect((await _ticket(r.db, 'r1-1')).status.wire, 'to_resend');
      final log = (await _logs(r.db, LogAction.ticketReopen)).single;
      expect(log.data['reason'], 'يتوقف بعد دقيقة');
    });
  });
}
