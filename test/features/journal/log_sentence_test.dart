import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/customer_edit.dart' show customerUpdateAction;
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/features/journal/log_sentence.dart';
import 'package:islah/l10n/app_localizations.dart';

LogEntry _e(String action, Map<String, dynamic> data, {String label = 'LBL', List<String> tickets = const ['t1', 't2']}) =>
    LogEntry(
      id: 'l',
      at: DateTime(2026, 3, 1),
      by: const Actor(uid: 'u', name: 'Yacine', role: UserRole.agent),
      action: action,
      entityType: 'x',
      entityId: 'x',
      entityLabel: label,
      ticketIds: tickets,
      data: data,
    );

final _ticket = Ticket.fromMap('t1', {
  'number': 'R26-0001-1',
  'receptionNumber': 'R26-0001',
  'cycles': [
    {'n': 1, 'bonNumber': 'B-9'},
  ],
});

/// Every action with the data its writer really produces.
final _written = <LogEntry>[
  _e(LogAction.receptionCreate, {'number': 'R26-0001', 'customer': 'Kamel', 'units': 3}),
  _e(LogAction.customerCreate, {'name': 'Kamel', 'phone': '0558471266', 'commune': 'Alger'}),
  _e(LogAction.shipmentCreate, {'bonNumber': 'B-9', 'units': 2, 'agent': 'Ali Ben'}, label: 'B-9'),
  _e(LogAction.returnCreate, {
    'docNumber': 'BR-5',
    'received': 1,
    'missing': 1,
    'verdicts': {'t1': 'repar', 't2': 'nolivre'},
  }, label: 'BR-5'),
  _e(LogAction.ticketCheck, {'ok': true, 'note': null}),
  _e(LogAction.ticketCheck, {'ok': false, 'note': 'chauffe'}),
  _e(LogAction.ticketCancel, {'reason': 'repris'}),
  _e(LogAction.ticketResend, {'reason': 'x'}),
  _e(LogAction.userCreate, {'displayName': 'Agent Un', 'username': 'a1', 'role': 'agent'}),
  _e(LogAction.userUpdate, {}),
  _e(LogAction.userDisable, {}),
  _e(LogAction.userEnable, {}),
  _e(LogAction.userDelete, {}),
  _e(LogAction.authLogin, {}),
  // No writer yet: neutral sentence, never the raw action string.
  _e(LogAction.ticketNotify, {}),
  _e(LogAction.ticketDeliver, {}),
  _e(LogAction.ticketReopen, {}),
  _e(LogAction.ticketUpdate, {}),
  _e('something.unknown', {}),
  _e(customerUpdateAction, {'name': 'Kamel', 'phone': '0558471266', 'commune': 'Alger'}),
];

Future<List<String>> _sentences(WidgetTester tester, String lang, {Ticket? ticket}) async {
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ),
  );
  return [for (final e in _written) logSentence(ctx, e, ticket: ticket)];
}

void main() {
  for (final lang in ['ar', 'fr']) {
    for (final inTicket in [false, true]) {
      testWidgets('$lang ${inTicket ? 'ticket timeline' : 'journal'}: a sentence per action, never the raw action', (
        tester,
      ) async {
        final out = await _sentences(tester, lang, ticket: inTicket ? _ticket : null);
        for (var i = 0; i < out.length; i++) {
          final s = out[i];
          expect(s.trim(), isNotEmpty, reason: _written[i].action);
          expect(s.contains(RegExp(r'[a-z]+\.[a-z]+')), isFalse, reason: 'raw action in "$s"');
          expect(s.contains('{p'), isFalse, reason: s);
        }
      });
    }
  }

  testWidgets('journal sentences carry the written data (fr)', (tester) async {
    final o = await _sentences(tester, 'fr');
    expect(o[0], 'a reçu 3 appareils de Kamel · R26-0001');
    expect(o[1], 'a ajouté le client Kamel');
    expect(o[2], 'a remis le bon B-9 (2 appareils) à Ali Ben');
    expect(o[3], 'a saisi le retour BR-5 : 1 reçus, 1 non livrés');
    expect(o[4], 'a testé LBL : OK');
    expect(o[5], 'a testé LBL : en panne');
    expect(o[6], 'a annulé LBL');
    expect(o[7], 'a mis LBL en renvoi');
    expect(o[8], 'a créé le compte Agent Un');
    expect(o[14], 'Action sur LBL'); // notify: no writer yet
  });

  testWidgets('a corrected customer is worded in both languages', (tester) async {
    expect((await _sentences(tester, 'fr')).last, 'a modifié le client Kamel');
    expect((await _sentences(tester, 'ar')).last, 'عدّل الزبون Kamel');
  });

  testWidgets('journal sentences carry the written data (ar)', (tester) async {
    final o = await _sentences(tester, 'ar');
    expect(o[6], 'ألغى LBL');
    expect(o[0], contains('R26-0001'));
    expect(o[2], contains('Ali Ben'));
    expect(o[14], 'عملية على LBL');
  });

  testWidgets('ticket timeline wording, cancel worded once (fr)', (tester) async {
    final o = await _sentences(tester, 'fr', ticket: _ticket);
    expect(o[0], contains('R26-0001'));
    expect(o[2], contains('B-9'));
    expect(o[2], contains('1')); // cycle number
    expect(o[3], contains('BR-5')); // verdict repar of t1
    expect(o[4], 'Testé en magasin : fonctionne');
    expect(o[5], 'Testé : toujours en panne');
    expect(o[6], 'a annulé le dossier');
    expect(o[7], 'Mis en renvoi');
  });

  testWidgets('ticket timeline: NO LIVRE verdict, Arabic cancel', (tester) async {
    final t2 = Ticket.fromMap('t2', {'number': 'n', 'receptionNumber': 'r'});
    final ar = await _sentences(tester, 'ar', ticket: t2);
    expect(ar[3], contains('NO LIVRE'));
    expect(ar[6], 'ألغى الملف');
  });
}
