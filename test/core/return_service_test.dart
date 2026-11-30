import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/return_service_impl.dart';
import 'package:islah/core/data/shipment_service_impl.dart';
import 'package:islah/core/data/ticket_transitions.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

const yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);
const agent = SoficlefAgent(id: '', firstName: 'Karim', lastName: 'Benali', phone: '0661000000');

const kamel = CustomerInput(
  name: 'Kamel Touati',
  phone: '0558471266',
  hasWhatsapp: true,
  wilaya: 16,
  commune: 'El Harrach',
);

Matcher throwsWorkflow(WorkflowErrorCode code) => throwsA(isA<WorkflowError>().having((e) => e.code, 'code', code));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreShipmentService shipments;
  late FirestoreReturnService returns;
  late Reception rec;
  late List<String> ids;
  final sentAt = DateTime(2026, 11, 3);
  final backAt = DateTime(2026, 11, 20);

  Future<Map<String, dynamic>> data(String col, String id) async => (await db.collection(col).doc(id).get()).data()!;
  Future<Ticket> ticket(String id) async => Ticket.fromMap(id, await data(Col.tickets, id));
  Future<Shipment> shipment(String bon) async => Shipment.fromMap(bon, await data(Col.shipments, bon));
  Future<Map<String, int>> counts() async =>
      Reception.fromMap(rec.id, await data(Col.receptions, rec.id)).counts..removeWhere((_, v) => v == 0);

  Future<void> expectCountsInSync() async {
    final actual = <String, int>{};
    for (final id in ids) {
      final t = await ticket(id);
      actual[t.status.wire] = (actual[t.status.wire] ?? 0) + 1;
      if (t.missing) actual[missingCountKey] = (actual[missingCountKey] ?? 0) + 1;
    }
    expect(await counts(), actual);
  }

  Future<Map<String, Map<String, Object?>>> dump() async => {
    for (final c in [Col.tickets, Col.receptions, Col.shipments, Col.returns, Col.soficlefAgents, Col.photos, Col.logs])
      c: {for (final d in (await db.collection(c).get()).docs) d.id: d.data().toString()},
  };

  ReturnUnit unit(int i, Verdict v, {String bon = 'B-1', String? iv}) =>
      ReturnUnit(ticketId: ids[i], bonNumber: bon, ref: i < 5 ? 'DCD-771' : 'DCD-791', verdict: v, intervention: iv);

  Future<ReturnDoc> ret(List<ReturnUnit> units, {String doc = 'RT-1', List<UnmatchedLine> unmatched = const []}) =>
      returns.create(
        by: yacine,
        docNumber: doc,
        date: backAt,
        agent: agent,
        bonNumbers: const ['B-1'],
        units: units,
        unmatched: unmatched,
      );

  setUp(() async {
    db = FakeFirebaseFirestore();
    final receptions = FirestoreReceptionService(db, clock: () => DateTime(2026, 11, 2));
    shipments = FirestoreShipmentService(db, clock: () => DateTime(2026, 11, 3));
    returns = FirestoreReturnService(db, clock: () => DateTime(2026, 11, 24, 10, 5));
    rec = await receptions.create(
      by: yacine,
      newCustomer: kamel,
      lines: const [
        ReceptionLineInput(ref: 'DCD-771', qty: 5),
        ReceptionLineInput(ref: 'DCD-791', qty: 2),
      ],
    );
    ids = rec.ticketIds;
    await shipments.create(by: yacine, bonNumber: 'B-1', date: sentAt, agent: agent, ticketIds: ids);
  });

  test('all six verdicts map to the right status; NO LIVRE stays at_soficlef + missing', () async {
    final verdicts = Verdict.values; // repar, noRepar, hg, avoir, echange, noLivre
    final doc = await ret([
      for (var i = 0; i < verdicts.length; i++) unit(i, verdicts[i], iv: i == 0 ? ' MECANISME ' : null),
    ]);
    const expected = {
      Verdict.repar: TicketStatus.ready,
      Verdict.noRepar: TicketStatus.notRepaired,
      Verdict.hg: TicketStatus.hg,
      Verdict.avoir: TicketStatus.avoir,
      Verdict.echange: TicketStatus.exchange,
      Verdict.noLivre: TicketStatus.atSoficlef,
    };
    for (var i = 0; i < verdicts.length; i++) {
      final t = await ticket(ids[i]);
      final c = t.lastCycle!;
      expect(t.status, expected[verdicts[i]], reason: verdicts[i].code);
      expect(t.missing, verdicts[i] == Verdict.noLivre);
      expect(c.verdict, verdicts[i]);
      expect(c.returnId, doc.id);
      expect(c.returnDocNumber, 'RT-1');
      expect(c.returnedAt, verdicts[i] == Verdict.noLivre ? isNull : backAt);
      expect(c.sentAt, sentAt);
    }
    expect((await ticket(ids[0])).lastCycle!.intervention, 'MECANISME');
    expect((await ticket(ids[6])).status, TicketStatus.atSoficlef); // not on the document
    await expectCountsInSync();
    expect(await counts(), {
      'ready': 1,
      'not_repaired': 1,
      'hg': 1,
      'avoir': 1,
      'exchange': 1,
      'at_soficlef': 2,
      'missing': 1,
    });

    final sh = await shipment('B-1');
    expect(sh.returnedCount, 5);
    expect(sh.closed, isFalse);

    final raw = await data(Col.returns, doc.id);
    expect(raw['docNumber'], 'RT-1');
    expect((raw['date'] as Timestamp).toDate(), backAt);
    expect(raw['bonNumbers'], ['B-1']);
    expect(raw['receivedCount'], 5);
    expect(raw['missingCount'], 1);
    expect(raw['createdBy'], yacine.uid);
    expect(raw['units'], hasLength(6));
    expect((raw['units'] as List).first, {
      'ticketId': ids[0],
      'bonNumber': 'B-1',
      'ref': 'DCD-771',
      'verdict': 'repar',
      'intervention': 'MECANISME',
    });
    expect(ReturnDoc.fromMap(doc.id, raw).units.map((u) => u.verdict), verdicts);

    final logId = raw['lastLogId'] as String;
    final log = LogEntry.fromMap(logId, await data(Col.logs, logId));
    expect(log.action, LogAction.returnCreate);
    expect(log.entityType, 'return');
    expect(log.entityId, doc.id);
    expect(log.entityLabel, 'RT-1');
    expect(log.ticketIds, ids.sublist(0, 6));
    expect(log.data['docNumber'], 'RT-1');
    expect(log.data['received'], 5);
    expect(log.data['missing'], 1);
    expect(log.data['verdicts'], {for (var i = 0; i < 6; i++) ids[i]: verdicts[i].wire});
    for (var i = 0; i < 6; i++) {
      expect((await data(Col.tickets, ids[i]))['lastLogId'], logId);
    }
    expect((await data(Col.tickets, ids[6]))['lastLogId'], isNot(logId));
    expect((await data(Col.receptions, rec.id))['lastLogId'], logId);
    expect((await data(Col.shipments, 'B-1'))['lastLogId'], logId);
  });

  test('NO LIVRE device arrives in a later return; bon closes across partial returns', () async {
    await ret([for (var i = 0; i < 4; i++) unit(i, Verdict.repar), unit(4, Verdict.noLivre)], doc: 'RT-1');
    expect((await shipment('B-1')).returnedCount, 4);
    expect((await ticket(ids[4])).display, DisplayStatus.missing);
    await expectCountsInSync();

    // Still missing in a second document: no double count, still missing.
    await ret([unit(4, Verdict.noLivre), unit(5, Verdict.hg)], doc: 'RT-2');
    expect((await shipment('B-1')).returnedCount, 5);
    expect((await counts())['missing'], 1);
    await expectCountsInSync();

    final third = await ret([unit(4, Verdict.repar), unit(6, Verdict.echange)], doc: 'RT-3');
    final t = await ticket(ids[4]);
    expect(t.status, TicketStatus.ready);
    expect(t.missing, isFalse);
    expect(t.lastCycle!.verdict, Verdict.repar);
    expect(t.lastCycle!.returnId, third.id);
    expect(t.lastCycle!.returnDocNumber, 'RT-3');
    expect(t.lastCycle!.returnedAt, backAt);
    expect(t.cycleCount, 1);
    final sh = await shipment('B-1');
    expect(sh.returnedCount, 7);
    expect(sh.closed, isTrue);
    expect(await counts(), {'ready': 5, 'hg': 1, 'exchange': 1});
    await expectCountsInSync();

    // Every device is back: a fourth return of any of them is stale.
    await expectLater(ret([unit(0, Verdict.repar)], doc: 'RT-4'), throwsWorkflow(WorkflowErrorCode.stale));
  });

  test('a unit whose bon is not its ticket\'s last bon is refused and nothing is written', () async {
    final before = await dump();
    await expectLater(
      ret([unit(0, Verdict.repar), unit(1, Verdict.repar, bon: 'B-9')]),
      throwsWorkflow(WorkflowErrorCode.invalidInput),
    );
    expect(await dump(), before);
  });

  test('a ticket not at SOFICLEF is stale and nothing is written', () async {
    await ret([unit(0, Verdict.repar)]);
    final before = await dump();
    await expectLater(
      ret([unit(1, Verdict.repar), unit(0, Verdict.hg)], doc: 'RT-2'),
      throwsWorkflow(WorkflowErrorCode.stale),
    );
    expect(await dump(), before);
  });

  test('invalid input: nothing to record, same ticket twice, bad unmatched line', () async {
    await expectLater(ret(const []), throwsWorkflow(WorkflowErrorCode.invalidInput));
    await expectLater(
      ret([unit(0, Verdict.repar), unit(0, Verdict.hg)]),
      throwsWorkflow(WorkflowErrorCode.invalidInput),
    );
    await expectLater(
      ret(const [], unmatched: const [UnmatchedLine(ref: ' ', qty: 1)]),
      throwsWorkflow(WorkflowErrorCode.invalidInput),
    );
    await expectLater(
      ret(const [], unmatched: const [UnmatchedLine(ref: 'X', qty: 0)]),
      throwsWorkflow(WorkflowErrorCode.invalidInput),
    );
    await expectLater(ret([unit(0, Verdict.repar, bon: '')]), throwsWorkflow(WorkflowErrorCode.invalidInput));
    expect((await db.collection(Col.returns).get()).size, 0);
  });

  test('empty docNumber is generated from the clock; unmatched-only document is kept', () async {
    final doc = await ret(
      const [],
      doc: '  ',
      unmatched: const [UnmatchedLine(ref: ' 266-AR ', qty: 2, verdict: Verdict.noRepar, note: ' pas à nous ')],
    );
    expect(doc.docNumber, 'RT-261124-1005');
    final raw = await data(Col.returns, doc.id);
    expect(raw['docNumber'], 'RT-261124-1005');
    expect(raw['unmatched'], [
      {'ref': '266-AR', 'qty': 2, 'verdict': 'norepar', 'note': 'pas à nous'},
    ]);
    expect(raw['units'], isEmpty);
    expect(raw['receivedCount'], 0);
    expect((await shipment('B-1')).returnedCount, 0);
    final log = await data(Col.logs, raw['lastLogId'] as String);
    expect(log['action'], LogAction.returnCreate);
    expect(log['ticketIds'], isEmpty);
  });

  test('agent handling and scan photos', () async {
    final before = (await db.collection(Col.soficlefAgents).get()).size;
    final scan = Uint8List.fromList(List.filled(500, 3));
    final scan2 = Uint8List.fromList(List.filled(400, 4));
    final doc = await returns.create(
      by: yacine,
      docNumber: 'RT-9',
      date: backAt,
      agent: const SoficlefAgent(id: '', firstName: 'Samir', lastName: 'Haddad', phone: '0770'),
      bonNumbers: const [],
      units: [unit(0, Verdict.repar)],
      scans: [scan, scan2],
    );
    expect((await db.collection(Col.soficlefAgents).get()).size, before + 1);
    expect(doc.agent.id, isNotEmpty);
    expect((await data(Col.soficlefAgents, doc.agent.id))['lastSeenAt'], isA<Timestamp>());
    expect(doc.bonNumbers, ['B-1']); // taken from the units
    final photo = await data(Col.photos, doc.scanPhotoId!);
    expect((photo['bytes'] as Blob).bytes, scan);
    expect(photo['kind'], 'return');
    expect(photo['returnId'], doc.id);
    expect(photo.keys.length, lessThanOrEqualTo(8));
    expect((await data(Col.returns, doc.id))['scanPhotoId'], doc.scanPhotoId);
    expect(doc.scanPhotoIds, hasLength(2));
    expect((await data(Col.returns, doc.id))['scanPhotoIds'], doc.scanPhotoIds);
    final photo2 = await data(Col.photos, doc.scanPhotoIds[1]);
    expect((photo2['bytes'] as Blob).bytes, scan2);
    expect(photo2['returnId'], doc.id);
    // Older documents stored only `scanPhotoId`.
    final old = ReturnDoc.fromMap('old', {'scanPhotoId': 'p1'});
    expect(old.scanPhotoIds, ['p1']);
    expect(old.scanPhotoId, 'p1');

    // Same agent picked again: no new document.
    await returns.create(
      by: yacine,
      docNumber: 'RT-10',
      date: backAt,
      agent: doc.agent,
      bonNumbers: const ['B-1'],
      units: [unit(1, Verdict.repar)],
    );
    expect((await db.collection(Col.soficlefAgents).get()).size, before + 1);
  });
}
