import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/shipment_service_impl.dart';
import 'package:islah/core/data/ticket_transitions.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

const yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);
const newAgent = SoficlefAgent(id: '', firstName: ' Karim ', lastName: 'Benali ', phone: '0661 00 00 00');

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
  late FirestoreReceptionService receptions;
  late FirestoreShipmentService shipments;
  late Reception rec;
  final date = DateTime(2026, 11, 3);

  Future<Map<String, dynamic>> data(String col, String id) async => (await db.collection(col).doc(id).get()).data()!;
  Future<Ticket> ticket(String id) async => Ticket.fromMap(id, await data(Col.tickets, id));
  Future<int> count(String col) async => (await db.collection(col).get()).size;

  Future<void> expectCountsInSync(Reception r) async {
    final stored = Reception.fromMap(r.id, await data(Col.receptions, r.id)).counts..removeWhere((_, v) => v == 0);
    final actual = <String, int>{};
    for (final id in r.ticketIds) {
      final t = await ticket(id);
      actual[t.status.wire] = (actual[t.status.wire] ?? 0) + 1;
      if (t.missing) actual[missingCountKey] = (actual[missingCountKey] ?? 0) + 1;
    }
    expect(stored, actual);
  }

  /// Every document of the collections a SOFICLEF write can touch, to prove
  /// a refused call wrote nothing. (`FakeFirebaseFirestore.dump()` is not used:
  /// it shows stale values for updated documents.)
  Future<Map<String, Map<String, Object?>>> dump() async => {
    for (final c in [Col.tickets, Col.receptions, Col.shipments, Col.returns, Col.soficlefAgents, Col.photos, Col.logs])
      c: {for (final d in (await db.collection(c).get()).docs) d.id: d.data().toString()},
  };

  setUp(() async {
    db = FakeFirebaseFirestore();
    receptions = FirestoreReceptionService(db, clock: () => DateTime(2026, 11, 2));
    shipments = FirestoreShipmentService(db, clock: () => DateTime(2026, 11, 3, 9));
    rec = await receptions.create(
      by: yacine,
      newCustomer: kamel,
      lines: const [
        ReceptionLineInput(ref: 'DCD-771', qty: 5),
        ReceptionLineInput(ref: 'DCD-791', qty: 2),
      ],
    );
  });

  test('ships 7 tickets: lines grouped by ref in first-seen order, cycle 1, counts, log', () async {
    final ids = rec.ticketIds;
    // B first, then the five A, then the second B.
    final order = [ids[5], ids[0], ids[1], ids[2], ids[3], ids[4], ids[6]];
    final sh = await shipments.create(by: yacine, bonNumber: ' 35417 ', date: date, agent: newAgent, ticketIds: order);

    expect(sh.bonNumber, '35417');
    expect(sh.lines.map((l) => (l.ref, l.qty)), [('DCD-791', 2), ('DCD-771', 5)]);
    expect(sh.lines.first.ticketIds, [ids[5], ids[6]]);
    expect(sh.unitCount, 7);
    expect(sh.agent.id, isNotEmpty);
    expect(sh.agent.fullName, 'Karim Benali');

    final doc = await data(Col.shipments, '35417');
    expect(doc['bonNumber'], '35417');
    expect((doc['date'] as Timestamp).toDate(), date);
    expect(doc['lines'], [
      {
        'ref': 'DCD-791',
        'qty': 2,
        'ticketIds': [ids[5], ids[6]],
      },
      {'ref': 'DCD-771', 'qty': 5, 'ticketIds': ids.sublist(0, 5)},
    ]);
    expect(doc['ticketIds'], order);
    expect(doc['unitCount'], 7);
    expect(doc['returnedCount'], 0);
    expect(doc['status'], 'open');
    expect(doc['scanPhotoId'], isNull);
    expect(doc['createdBy'], yacine.uid);
    expect(doc['updatedBy'], yacine.uid);
    expect(doc['agent'], {'id': sh.agent.id, 'firstName': 'Karim', 'lastName': 'Benali', 'phone': '0661 00 00 00'});

    final agent = await data(Col.soficlefAgents, sh.agent.id);
    expect(agent['firstName'], 'Karim');
    expect(agent['lastSeenAt'], isA<Timestamp>());

    for (final id in ids) {
      final raw = await data(Col.tickets, id);
      final t = Ticket.fromMap(id, raw);
      expect(t.status, TicketStatus.atSoficlef);
      expect(t.missing, isFalse);
      expect(t.currentBon, '35417');
      expect(raw['cycleCount'], 1);
      expect(t.cycles.single.n, 1);
      expect(t.cycles.single.bonNumber, '35417');
      expect(t.cycles.single.sentAt, date);
      expect(t.cycles.single.verdict, isNull);
      expect(raw['lastLogId'], doc['lastLogId']);
    }
    expect((await data(Col.receptions, rec.id))['lastLogId'], doc['lastLogId']);
    await expectCountsInSync(rec);
    expect(Reception.fromMap(rec.id, await data(Col.receptions, rec.id)).counts['at_soficlef'], 7);

    final log = LogEntry.fromMap(doc['lastLogId'] as String, await data(Col.logs, doc['lastLogId'] as String));
    expect(log.action, LogAction.shipmentCreate);
    expect(log.by.uid, yacine.uid);
    expect(log.entityType, 'shipment');
    expect(log.entityId, '35417');
    expect(log.ticketIds, order);
    expect(log.data, {'bonNumber': '35417', 'units': 7, 'agent': 'Karim Benali'});
  });

  test('duplicate bon is refused and writes nothing', () async {
    await shipments.create(by: yacine, bonNumber: '35417', date: date, agent: newAgent, ticketIds: [rec.ticketIds[0]]);
    final before = await dump();
    await expectLater(
      shipments.create(by: yacine, bonNumber: '35417', date: date, agent: newAgent, ticketIds: [rec.ticketIds[1]]),
      throwsWorkflow(WorkflowErrorCode.duplicateBon),
    );
    expect(await dump(), before);
    expect((await ticket(rec.ticketIds[1])).status, TicketStatus.received);
  });

  test('shipping an already-sent, delivered or cancelled ticket is stale and writes nothing', () async {
    final ids = rec.ticketIds;
    await shipments.create(by: yacine, bonNumber: 'B-1', date: date, agent: newAgent, ticketIds: [ids[0]]);
    await db.collection(Col.tickets).doc(ids[1]).update({'status': 'delivered'});
    await db.collection(Col.tickets).doc(ids[2]).update({'status': 'cancelled'});
    final before = await dump();
    for (final bad in [ids[0], ids[1], ids[2]]) {
      await expectLater(
        shipments.create(by: yacine, bonNumber: 'B-2', date: date, agent: newAgent, ticketIds: [ids[3], bad]),
        throwsWorkflow(WorkflowErrorCode.stale),
      );
    }
    expect(await dump(), before);
  });

  test('invalid input: empty or illegal bon, no tickets, duplicates, unknown ticket, nameless agent', () async {
    final id = rec.ticketIds[0];
    Future<Shipment> ship(String bon, List<String> ids, {SoficlefAgent agent = newAgent}) =>
        shipments.create(by: yacine, bonNumber: bon, date: date, agent: agent, ticketIds: ids);
    await expectLater(ship('  ', [id]), throwsWorkflow(WorkflowErrorCode.invalidInput));
    await expectLater(ship('35/417', [id]), throwsWorkflow(WorkflowErrorCode.invalidInput));
    await expectLater(ship('__x__', [id]), throwsWorkflow(WorkflowErrorCode.invalidInput));
    await expectLater(ship('B-1', []), throwsWorkflow(WorkflowErrorCode.invalidInput));
    await expectLater(ship('B-1', [id, id]), throwsWorkflow(WorkflowErrorCode.invalidInput));
    await expectLater(
      ship('B-1', [id], agent: const SoficlefAgent(id: '', firstName: ' ', lastName: '', phone: '')),
      throwsWorkflow(WorkflowErrorCode.invalidInput),
    );
    await expectLater(ship('B-1', [id, 'nope']), throwsWorkflow(WorkflowErrorCode.notFound));
    expect(await count(Col.shipments), 0);
    expect((await ticket(id)).status, TicketStatus.received);
  });

  test('too many units is refused before any read', () async {
    final ids = [for (var i = 0; i < 498; i++) 't$i'];
    await expectLater(
      shipments.create(by: yacine, bonNumber: 'B-1', date: date, agent: newAgent, ticketIds: ids),
      throwsA(
        isA<WorkflowError>()
            .having((e) => e.code, 'code', WorkflowErrorCode.invalidInput)
            .having((e) => e.detail, 'detail', 'too many units'),
      ),
    );
  });

  test('existing agent: lastSeenAt is bumped, no new agent document', () async {
    await db.collection(Col.soficlefAgents).doc('ag1').set({
      'firstName': 'Karim',
      'lastName': 'Benali',
      'phone': '0661',
      'lastSeenAt': Timestamp.fromMillisecondsSinceEpoch(0),
    });
    final sh = await shipments.create(
      by: yacine,
      bonNumber: 'B-1',
      date: date,
      agent: const SoficlefAgent(id: 'ag1', firstName: 'Karim', lastName: 'Benali', phone: '0661'),
      ticketIds: [rec.ticketIds[0]],
    );
    expect(sh.agent.id, 'ag1');
    expect(await count(Col.soficlefAgents), 1);
    final agent = await data(Col.soficlefAgents, 'ag1');
    expect((agent['lastSeenAt'] as Timestamp).millisecondsSinceEpoch, greaterThan(0));
    expect((await data(Col.shipments, 'B-1'))['agent']['id'], 'ag1');
  });

  test('scan is stored as a photos document referenced by scanPhotoId', () async {
    final bytes = Uint8List.fromList(List.filled(1000, 7));
    final sh = await shipments.create(
      by: yacine,
      bonNumber: 'B-1',
      date: date,
      agent: newAgent,
      ticketIds: [rec.ticketIds[0]],
      scan: bytes,
    );
    expect(sh.scanPhotoId, isNotNull);
    expect((await data(Col.shipments, 'B-1'))['scanPhotoId'], sh.scanPhotoId);
    final photo = await data(Col.photos, sh.scanPhotoId!);
    expect((photo['bytes'] as Blob).bytes, bytes);
    expect(photo['kind'], 'bon');
    expect(photo['bonNumber'], 'B-1');
    expect(photo['createdBy'], yacine.uid);
    expect(photo.keys.length, lessThanOrEqualTo(8));

    await expectLater(
      shipments.create(
        by: yacine,
        bonNumber: 'B-2',
        date: date,
        agent: newAgent,
        ticketIds: [rec.ticketIds[1]],
        scan: Uint8List(307201),
      ),
      throwsWorkflow(WorkflowErrorCode.invalidInput),
    );
  });
}
