import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/widgets/ref_text.dart';
import 'package:islah/features/tickets/ticket_page.dart';
import 'package:islah/l10n/app_localizations.dart';

const _actor = Actor(uid: 'u1', name: 'Yacine Meziane', role: UserRole.agent);

class FakeWorkflow implements TicketWorkflow {
  final calls = <String>[];
  Object? error;
  String? lastNote;
  String? lastReason;

  Future<void> _go(String name) async {
    calls.add(name);
    if (error != null) throw error!;
  }

  @override
  Future<void> check({
    required Actor by,
    required String ticketId,
    required bool ok,
    String? note,
  }) {
    lastNote = note;
    return _go('check:$ok');
  }

  @override
  Future<void> resend({
    required Actor by,
    required String ticketId,
    String? reason,
  }) {
    lastReason = reason;
    return _go('resend');
  }

  @override
  Future<void> cancel({
    required Actor by,
    required String ticketId,
    required String reason,
  }) {
    lastReason = reason;
    return _go('cancel');
  }
}

class FakePhotos implements PhotoStore {
  @override
  Future<Uint8List> compress(String filePath) async => Uint8List(0);
  @override
  Future<Uint8List?> load(String photoId) async => null;
}

Map<String, dynamic> cycleMap(
  int n, {
  String bon = 'B-1',
  Map<String, dynamic> extra = const {},
}) => {
  'n': n,
  'bonNumber': bon,
  'sentAt': Timestamp.fromDate(DateTime(2026, 3, n)),
  ...extra,
};

Future<void> seedTicket(
  FakeFirebaseFirestore db, {
  String id = 't1',
  String status = 'received',
  bool missing = false,
  String? shopCheck,
  List<Map<String, dynamic>> cycles = const [],
}) {
  return db.collection(Col.tickets).doc(id).set({
    'number': 'R26-0052-3',
    'receptionId': 'r1',
    'receptionNumber': 'R26-0052',
    'index': 3,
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
    'fault': 'لا يشتغل',
    'photoIds': <String>[],
    'receivedAt': Timestamp.fromDate(DateTime(2026, 3, 1)),
    'cycles': cycles,
    'shopCheck': shopCheck,
  });
}

Future<({FakeFirebaseFirestore db, FakeWorkflow wf})> pumpTicket(
  WidgetTester tester, {
  String id = 't1',
  Locale locale = const Locale('ar'),
  Future<void> Function(FakeFirebaseFirestore db)? seed,
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  if (seed != null) await seed(db);
  final wf = FakeWorkflow();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        ticketWorkflowProvider.overrideWithValue(wf),
        photoStoreProvider.overrideWithValue(FakePhotos()),
        actorProvider.overrideWithValue(_actor),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: TicketPage(ticketId: id),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db: db, wf: wf);
}

const _ko = Key('act-check-ko');
const _ok = Key('act-check-ok');
const _cancel = Key('act-cancel');
const _resend = Key('act-resend');
final _all = [_ko, _ok, _cancel, _resend];

void expectOnly(List<Key> shown) {
  for (final k in _all) {
    expect(
      find.byKey(k),
      shown.contains(k) ? findsOneWidget : findsNothing,
      reason: '$k',
    );
  }
}

void main() {
  testWidgets('received: only cancel; reason is required', (tester) async {
    final r = await pumpTicket(tester, seed: (db) => seedTicket(db));
    expectOnly([_cancel]);

    await tester.tap(find.byKey(_cancel));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sheet-confirm')));
    await tester.pumpAndSettle();
    expect(r.wf.calls, isEmpty);
    expect(find.text('أكمل الحقول المطلوبة'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('sheet-note')),
      '  الزبون غيّر رأيه ',
    );
    await tester.tap(find.byKey(const Key('sheet-confirm')));
    await tester.pumpAndSettle();
    expect(r.wf.calls, ['cancel']);
    expect(r.wf.lastReason, 'الزبون غيّر رأيه');
    expect(find.text('تم الحفظ'), findsOneWidget);
  });

  testWidgets(
    'ready, not tested: ok / ko buttons; ko passes the note and needs none',
    (tester) async {
      final r = await pumpTicket(
        tester,
        seed: (db) => seedTicket(db, status: 'ready', cycles: [cycleMap(1)]),
      );
      expectOnly([_ko, _ok]);

      await tester.tap(find.byKey(_ko));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet-confirm')));
      await tester.pumpAndSettle();
      expect(r.wf.calls, ['check:false']);
      expect(r.wf.lastNote, isNull);

      await tester.tap(find.byKey(_ko));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('sheet-note')),
        'سخونة زائدة',
      );
      await tester.tap(find.byKey(const Key('sheet-confirm')));
      await tester.pumpAndSettle();
      expect(r.wf.calls, ['check:false', 'check:false']);
      expect(r.wf.lastNote, 'سخونة زائدة');

      await tester.tap(find.byKey(_ok));
      await tester.pumpAndSettle();
      expect(r.wf.calls.last, 'check:true');
    },
  );

  testWidgets('ready and tested: no action, banner says tested', (
    tester,
  ) async {
    await pumpTicket(
      tester,
      seed: (db) => seedTicket(
        db,
        status: 'ready',
        shopCheck: 'ok',
        cycles: [cycleMap(1)],
      ),
    );
    expectOnly([]);
    expect(find.text('جُرِّب ويشتغل. أبلغ الزبون ثم سلّمه.'), findsOneWidget);
  });

  for (final s in ['not_repaired', 'hg']) {
    testWidgets('$s: resend with confirmation sheet and optional reason', (
      tester,
    ) async {
      final r = await pumpTicket(
        tester,
        seed: (db) => seedTicket(db, status: s, cycles: [cycleMap(1)]),
      );
      expectOnly([_resend]);
      await tester.tap(find.byKey(_resend));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet-confirm')));
      await tester.pumpAndSettle();
      expect(r.wf.calls, ['resend']);
      expect(r.wf.lastReason, isNull);
    });
  }

  for (final s in [
    'at_soficlef',
    'to_resend',
    'exchange',
    'avoir',
    'delivered',
    'cancelled',
  ]) {
    testWidgets('$s: no action buttons', (tester) async {
      await pumpTicket(
        tester,
        seed: (db) => seedTicket(db, status: s, cycles: [cycleMap(1)]),
      );
      expectOnly([]);
      expect(find.byKey(const Key('ticket-banner')), findsOneWidget);
    });
  }

  testWidgets(
    'stale error shows the stale message and the button is usable again',
    (tester) async {
      final r = await pumpTicket(
        tester,
        seed: (db) => seedTicket(db, status: 'ready', cycles: [cycleMap(1)]),
      );
      r.wf.error = const WorkflowError.stale();
      await tester.tap(find.byKey(_ok));
      await tester.pumpAndSettle();
      expect(find.text('تغيّرت الحالة، حدِّث الصفحة'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.descendant(
                of: find.byKey(_ok),
                matching: find.byType(FilledButton),
              ),
            )
            .enabled,
        isTrue,
      );
    },
  );

  testWidgets('other errors show the generic message', (tester) async {
    final r = await pumpTicket(
      tester,
      seed: (db) => seedTicket(db, status: 'ready', cycles: [cycleMap(1)]),
    );
    r.wf.error = StateError('boom');
    await tester.tap(find.byKey(_ok));
    await tester.pumpAndSettle();
    expect(find.text('حدث خطأ، حاول مجددًا'), findsOneWidget);
  });

  testWidgets('two cycles render two cards, newest first', (tester) async {
    await pumpTicket(
      tester,
      seed: (db) => seedTicket(
        db,
        status: 'ready',
        cycles: [
          cycleMap(
            1,
            bon: 'B-1',
            extra: {
              'returnedAt': Timestamp.fromDate(DateTime(2026, 3, 9)),
              'verdict': 'norepar',
              'shopCheck': 'ko',
              'shopCheckNote': 'ما زال معطلًا',
            },
          ),
          cycleMap(
            2,
            bon: 'B-2',
            extra: {
              'verdict': 'repar',
              'returnedAt': Timestamp.fromDate(DateTime(2026, 3, 20)),
            },
          ),
        ],
      ),
    );
    expect(find.byKey(const Key('cycle-1')), findsOneWidget);
    expect(find.byKey(const Key('cycle-2')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('cycle-2'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('cycle-1'))).dy),
    );
    expect(find.text('NO REPAR'), findsOneWidget);
    expect(find.text('REPAR'), findsOneWidget);
    expect(find.byKey(const Key('cycle-note-1')), findsOneWidget);
    expect(find.text('01/03/2026'), findsOneWidget);
  });

  testWidgets('NO LIVRE ticket shows the missing pill', (tester) async {
    await pumpTicket(
      tester,
      seed: (db) => seedTicket(
        db,
        status: 'at_soficlef',
        missing: true,
        cycles: [
          cycleMap(1, extra: {'verdict': 'nolivre', 'returnDocNumber': 'D-77'}),
        ],
      ),
    );
    expect(find.text('لم يصل'), findsWidgets);
    expect(find.text('عند SOFICLEF'), findsNothing);
  });

  testWidgets(
    'timeline lists events newest first with the user name; return uses data.verdicts',
    (tester) async {
      await pumpTicket(
        tester,
        seed: (db) async {
          await seedTicket(db, status: 'ready', cycles: [cycleMap(1)]);
          Future<void> log(
            String action,
            DateTime at,
            Map<String, dynamic> data, {
            String label = 'R26-0052',
          }) => db.collection(Col.logs).add({
            'at': Timestamp.fromDate(at),
            'by': _actor.toMap(),
            'action': action,
            'entity': {'type': 'x', 'id': 'x', 'label': label},
            'ticketIds': ['t1'],
            'data': data,
            'changes': {},
          });
          await log('reception.create', DateTime(2026, 3, 1, 9, 30), {
            'number': 'R26-0052',
          });
          await log(
            'shipment.create',
            DateTime(2026, 3, 2, 10),
            {},
            label: 'B-1',
          );
          await log('return.create', DateTime(2026, 3, 9, 11), {
            'docNumber': 'D-5',
            'verdicts': {'t1': 'repar'},
          }, label: 'D-5');
        },
      );
      final timeline = find.byKey(const Key('timeline'));
      expect(
        find.descendant(
          of: timeline,
          matching: find.textContaining('Yacine Meziane'),
        ),
        findsNWidgets(3),
      );
      expect(
        find.descendant(of: timeline, matching: find.textContaining('REPAR')),
        findsOneWidget,
      );
      final ret = tester
          .getTopLeft(
            find.descendant(
              of: timeline,
              matching: find.textContaining('REPAR'),
            ),
          )
          .dy;
      final recv = tester
          .getTopLeft(
            find.descendant(
              of: timeline,
              matching: find.textContaining('استُلم من الزبون'),
            ),
          )
          .dy;
      expect(ret, lessThan(recv));
      expect(find.text('09/03/2026 11:00'), findsOneWidget);
    },
  );

  testWidgets('missing ticket shows the not found state', (tester) async {
    await pumpTicket(tester, id: 'nope');
    expect(find.byKey(const Key('ticket-missing')), findsOneWidget);
  });

  testWidgets('Arabic is RTL and the ticket number stays LTR', (tester) async {
    await pumpTicket(tester, seed: (db) => seedTicket(db));
    final ctx = tester.element(find.byType(TicketPage));
    expect(Directionality.of(ctx), TextDirection.rtl);
    final number = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(RefText),
    );
    expect(number, findsOneWidget);
    final text = find.descendant(of: number, matching: find.text('R26-0052-3'));
    expect(Directionality.of(tester.element(text)), TextDirection.ltr);
  });

  testWidgets('French renders LTR with French banner', (tester) async {
    await pumpTicket(
      tester,
      locale: const Locale('fr'),
      seed: (db) => seedTicket(db),
    );
    expect(
      Directionality.of(tester.element(find.byType(TicketPage))),
      TextDirection.ltr,
    );
    expect(
      find.textContaining('Partira à la prochaine visite SOFICLEF'),
      findsOneWidget,
    );
  });

  testWidgets('customer commune is shown in Arabic in the Arabic UI and in French otherwise', (tester) async {
    await pumpTicket(tester, seed: (db) => seedTicket(db));
    final card = find.byKey(const Key('customer-card'));
    expect(find.descendant(of: card, matching: find.textContaining('باب الزوار')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('Bab Ezzouar')), findsNothing);
  });

  testWidgets('French keeps the French commune', (tester) async {
    await pumpTicket(tester, locale: const Locale('fr'), seed: (db) => seedTicket(db));
    final card = find.byKey(const Key('customer-card'));
    expect(find.descendant(of: card, matching: find.textContaining('Bab Ezzouar')), findsOneWidget);
  });

  testWidgets('no leaving while an action is in flight; its success is always reported', (tester) async {
    final db = FakeFirebaseFirestore();
    await seedTicket(db);
    final wf = _SlowWorkflow();
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firestoreProvider.overrideWithValue(db),
          ticketWorkflowProvider.overrideWithValue(wf),
          photoStoreProvider.overrideWithValue(FakePhotos()),
          actorProvider.overrideWithValue(_actor),
        ],
        child: MaterialApp(
          navigatorKey: navKey,
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const Scaffold(body: Text('HOME')),
        ),
      ),
    );
    navKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const TicketPage(ticketId: 't1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_cancel));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('sheet-note')), 'سبب');
    await tester.tap(find.byKey(const Key('sheet-confirm')));
    await tester.pump();
    await tester.pump();
    expect(wf.gate.isCompleted, isFalse);

    // Back is refused while the write is pending.
    await navKey.currentState!.maybePop();
    await tester.pump();
    expect(find.byType(TicketPage), findsOneWidget);

    wf.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('تم الحفظ'), findsOneWidget);
    expect(find.text('حدث خطأ، حاول مجددًا'), findsNothing);
  });
}

class _SlowWorkflow extends FakeWorkflow {
  final gate = Completer<void>();
  @override
  Future<void> cancel({required Actor by, required String ticketId, required String reason}) async {
    await gate.future;
    return super.cancel(by: by, ticketId: ticketId, reason: reason);
  }
}
