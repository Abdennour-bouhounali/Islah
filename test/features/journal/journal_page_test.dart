import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/features/journal/journal_page.dart';
import 'package:islah/features/journal/log_row.dart';
import 'package:islah/l10n/app_localizations.dart';

final _now = DateTime(2026, 10, 20, 15);

Future<void> _user(FakeFirebaseFirestore db, String uid, String name, {bool deleted = false}) =>
    db.collection(Col.users).doc(uid).set({
      'displayName': name,
      'username': uid,
      'phone': '',
      'role': 'agent',
      'active': !deleted,
      'deleted': deleted,
      'lang': 'ar',
    });

Future<void> _log(
  FakeFirebaseFirestore db,
  String id, {
  required String uid,
  required String name,
  required String action,
  required DateTime at,
  Map<String, dynamic> data = const {},
  String label = 'R26-0052-1',
}) =>
    db.collection(Col.logs).doc(id).set({
      'at': Timestamp.fromDate(at),
      'by': {'uid': uid, 'name': name, 'role': 'agent'},
      'action': action,
      'entity': {'type': 'ticket', 'id': 't1', 'label': label},
      'ticketIds': ['t1'],
      'data': data,
      'changes': <String, dynamic>{},
    });

Future<void> _seed(FakeFirebaseFirestore db) async {
  await _user(db, 'u1', 'Yacine Meziane');
  await _user(db, 'u2', 'Sara Hamdi');
  await _user(db, 'u3', 'Ancien Compte', deleted: true);
  await _log(db, 'l1', uid: 'u1', name: 'Yacine Meziane', action: LogAction.ticketDeliver, at: DateTime(2026, 10, 20, 10),
      data: {'to': 'Lyes Kaci', 'mode': 'pickup'});
  await _log(db, 'l2', uid: 'u2', name: 'Sara Hamdi', action: LogAction.ticketNotify, at: DateTime(2026, 10, 19, 10),
      data: {'via': 'whatsapp'});
  await _log(db, 'l3', uid: 'u1', name: 'Yacine Meziane', action: LogAction.ticketCheck, at: DateTime(2026, 10, 10, 10),
      data: {'ok': true});
  await _log(db, 'l4', uid: 'u2', name: 'Sara Hamdi', action: LogAction.ticketReopen, at: DateTime(2026, 9, 1, 10));
  await _log(db, 'l5', uid: 'u3', name: 'Ancien Compte', action: LogAction.authLogin, at: DateTime(2026, 8, 1, 10));
}

Future<FakeFirebaseFirestore> _pump(
  WidgetTester tester, {
  Future<void> Function(FakeFirebaseFirestore db) seed = _seed,
  Locale locale = const Locale('ar'),
}) async {
  tester.view.physicalSize = const Size(800, 6000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  await seed(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: const JournalPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

List<String> _shown(WidgetTester tester) => [
      for (final e in tester.widgetList<LogRow>(find.byType(LogRow))) e.entry.id,
    ];

void main() {
  test('periodRange: whole days, both ends included', () {
    final r7 = periodRange(JournalPeriod.last7, _now);
    expect((r7.from, r7.to), (DateTime(2026, 10, 14), DateTime(2026, 10, 20)));
    final today = periodRange(JournalPeriod.today, _now);
    expect((today.from, today.to), (DateTime(2026, 10, 20), DateTime(2026, 10, 20)));
    final all = periodRange(JournalPeriod.all, _now);
    expect((all.from, all.to), (null, null));
  });

  testWidgets('every operation, newest first, with who did it', (tester) async {
    await _pump(tester);
    expect(_shown(tester), ['l1', 'l2', 'l3', 'l4', 'l5']);
    expect(find.text('سلّم R26-0052-1 لـ Lyes Kaci'), findsOneWidget);
    expect(find.text('أبلغ زبون R26-0052-1 عبر واتساب'), findsOneWidget);
    // The chips list every account, even a deleted one: its lines stay.
    expect(find.byKey(const Key('chip-u3')), findsOneWidget);
    expect(find.byKey(const Key('journal-more')), findsNothing);
  });

  testWidgets('filter by user', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('chip-u2')));
    await tester.pumpAndSettle();
    expect(_shown(tester), ['l2', 'l4']);
    await tester.tap(find.byKey(const Key('chip-all')));
    await tester.pumpAndSettle();
    expect(_shown(tester), hasLength(5));
  });

  testWidgets('filter by kind of operation, combined with the user', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('journal-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-handover')));
    await tester.pumpAndSettle();
    expect(_shown(tester), ['l1', 'l2']);
    expect(find.text('الإبلاغ والتسليم'), findsOneWidget);

    await tester.tap(find.byKey(const Key('chip-u1')));
    await tester.pumpAndSettle();
    expect(_shown(tester), ['l1']);

    await tester.tap(find.byKey(const Key('journal-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-all')));
    await tester.pumpAndSettle();
    expect(_shown(tester), ['l1', 'l3']);
  });

  testWidgets('filter by date', (tester) async {
    await _pump(tester);
    Future<void> pick(String option) async {
      await tester.tap(find.byKey(const Key('journal-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('option-$option')));
      await tester.pumpAndSettle();
    }

    await pick('today');
    expect(_shown(tester), ['l1']);
    await pick('last7');
    expect(_shown(tester), ['l1', 'l2']);
    await pick('last30');
    expect(_shown(tester), ['l1', 'l2', 'l3']);
    await pick('all');
    expect(_shown(tester), hasLength(5));
  });

  testWidgets('nothing matches: empty state', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('chip-u3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('journal-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-soficlef')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-empty')), findsOneWidget);
  });

  testWidgets('long history loads page by page', (tester) async {
    await _pump(tester, seed: (db) async {
      for (var i = 0; i < 60; i++) {
        await _log(db, 'n$i',
            uid: 'u1', name: 'Yacine Meziane', action: LogAction.ticketCheck, at: DateTime(2026, 10, 1, 0, i));
      }
    });
    expect(tester.widgetList(find.byType(LogRow)).length, lessThanOrEqualTo(50));
    await tester.drag(find.byKey(const Key('journal-list')), const Offset(0, -20000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('journal-more')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('journal-list')), const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('log-n0')), findsOneWidget); // the oldest of the 60
    expect(find.byKey(const Key('journal-more')), findsNothing);
  });

  testWidgets('French', (tester) async {
    await _pump(tester, locale: const Locale('fr'));
    expect(find.text('Journal'), findsOneWidget);
    expect(find.text('Toutes les opérations'), findsOneWidget);
    expect(find.text('Toutes les dates'), findsOneWidget);
    expect(find.text('a remis R26-0052-1 à Lyes Kaci'), findsOneWidget);
  });
}
