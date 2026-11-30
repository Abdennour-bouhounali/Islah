import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/admin_delete.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/return_service_impl.dart';
import 'package:islah/core/data/shipment_service_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

const admin = Actor(uid: 'u-admin', name: 'Admin', role: UserRole.admin);
const yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);
const agent = SoficlefAgent(id: '', firstName: 'Karim', lastName: 'Benali', phone: '0661000000');

Matcher throwsWorkflow(WorkflowErrorCode code, [String? detail]) => throwsA(isA<WorkflowError>()
    .having((e) => e.code, 'code', code)
    .having((e) => detail == null || e.detail == detail, 'detail', true));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreAdminDelete del;
  late Reception rec;

  Future<bool> exists(String col, String id) async => (await db.collection(col).doc(id).get()).exists;
  Future<Map<String, dynamic>> data(String col, String id) async => (await db.collection(col).doc(id).get()).data()!;
  Future<List<LogEntry>> deletions() async {
    final q = await db.collection(Col.logs).where('action', isEqualTo: adminDeleteAction).get();
    return [for (final d in q.docs) LogEntry.fromMap(d.id, d.data())];
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    del = FirestoreAdminDelete(db);
    rec = await FirestoreReceptionService(db, clock: () => DateTime(2026, 5)).create(
      by: yacine,
      newCustomer: const CustomerInput(
          name: 'Kamel Touati', phone: '0558471266', hasWhatsapp: true, wilaya: 16, commune: 'El Harrach'),
      lines: [
        ReceptionLineInput(ref: 'DCD-771', qty: 2, photos: [Uint8List.fromList([1, 2, 3])]),
        const ReceptionLineInput(ref: 'DGA-454', qty: 1),
      ],
    );
  });

  test('only an admin can delete', () {
    expect(() => del.ticket(by: yacine, ticketId: rec.ticketIds[0]), throwsWorkflow(WorkflowErrorCode.invalidInput));
  });

  test('one device: gone from its order and its bon, shared photo kept, one log line', () async {
    final ids = rec.ticketIds; // DCD-771 x2 (one shared photo), DGA-454 x1
    await FirestoreShipmentService(db).create(
        by: yacine, bonNumber: 'B-1', date: DateTime(2026, 5, 2), agent: agent, ticketIds: ids);
    final photoId = (await data(Col.tickets, ids[0]))['photoIds'][0] as String;

    await del.ticket(by: admin, ticketId: ids[0]);

    expect(await exists(Col.tickets, ids[0]), isFalse);
    expect(await exists(Col.photos, photoId), isTrue, reason: 'device -2 still shows it');
    final r = Reception.fromMap(rec.id, await data(Col.receptions, rec.id));
    expect(r.ticketIds, [ids[1], ids[2]]);
    expect(r.counts['at_soficlef'], 2);
    expect([for (final l in r.lines) (l.ref, l.qty)], [('DCD-771', 1), ('DGA-454', 1)]);
    final sh = Shipment.fromMap('B-1', await data(Col.shipments, 'B-1'));
    expect(sh.ticketIds, [ids[1], ids[2]]);
    expect(sh.unitCount, 2);
    expect({for (final l in sh.lines) l.ref: l.qty}, {'DCD-771': 1, 'DGA-454': 1});

    final l = (await deletions()).single;
    expect(l.by.uid, admin.uid);
    expect((l.entityType, l.entityLabel), (DeletedKind.ticket, '${rec.number}-1'));
    expect(l.ticketIds, [ids[0]]);
    // Earlier history stays.
    final older = await db.collection(Col.logs).where('ticketIds', arrayContains: ids[0]).get();
    expect(older.docs.length, greaterThanOrEqualTo(3));
  });

  test('a returned device leaves the bon count right, and the bon closes when the rest is back', () async {
    final ids = rec.ticketIds;
    await FirestoreShipmentService(db).create(
        by: yacine, bonNumber: 'B-1', date: DateTime(2026, 5, 2), agent: agent, ticketIds: ids);
    await FirestoreReturnService(db).create(
      by: yacine,
      docNumber: 'RT-1',
      date: DateTime(2026, 5, 10),
      agent: agent,
      bonNumbers: ['B-1'],
      units: [
        ReturnUnit(ticketId: ids[0], bonNumber: 'B-1', ref: 'DCD-771', verdict: Verdict.repar),
        ReturnUnit(ticketId: ids[1], bonNumber: 'B-1', ref: 'DCD-771', verdict: Verdict.repar),
      ],
    );
    // ids[2] is still at SOFICLEF: deleting it closes the bon.
    await del.ticket(by: admin, ticketId: ids[2]);
    var sh = Shipment.fromMap('B-1', await data(Col.shipments, 'B-1'));
    expect((sh.unitCount, sh.returnedCount, sh.closed), (2, 2, true));

    await del.ticket(by: admin, ticketId: ids[0]);
    sh = Shipment.fromMap('B-1', await data(Col.shipments, 'B-1'));
    expect((sh.unitCount, sh.returnedCount, sh.closed), (1, 1, true));
  });

  test('the last device takes the order with it', () async {
    for (final id in rec.ticketIds) {
      await del.ticket(by: admin, ticketId: id);
    }
    expect(await exists(Col.receptions, rec.id), isFalse);
    expect((await data(Col.customers, rec.customer.id))['receptionCount'], 0);
    expect((await db.collection(Col.photos).get()).docs, isEmpty);
    expect((await deletions()).last.entityType, DeletedKind.reception);
  });

  test('a whole order, and a customer with all their orders', () async {
    final second = await FirestoreReceptionService(db).create(
      by: yacine,
      customerId: rec.customer.id,
      lines: const [ReceptionLineInput(ref: 'DWE-402', qty: 1)],
    );
    await del.reception(by: admin, receptionId: rec.id);
    expect(await exists(Col.receptions, rec.id), isFalse);
    for (final id in rec.ticketIds) {
      expect(await exists(Col.tickets, id), isFalse);
    }
    expect(await exists(Col.receptions, second.id), isTrue);

    await del.customer(by: admin, customerId: rec.customer.id);
    expect(await exists(Col.customers, rec.customer.id), isFalse);
    expect(await exists(Col.customerPhones, '0558471266'), isFalse);
    expect(await exists(Col.receptions, second.id), isFalse);
    expect(await exists(Col.tickets, second.ticketIds.single), isFalse);
    expect([for (final l in await deletions()) l.entityType], containsAll(['reception', 'customer']));
    // The phone can be registered again.
    await FirestoreReceptionService(db).create(
      by: yacine,
      newCustomer: const CustomerInput(name: 'K', phone: '0558471266', hasWhatsapp: false, wilaya: 16, commune: ''),
      lines: const [ReceptionLineInput(ref: 'X', qty: 1)],
    );
  });

  test('a photo leaves every device and order line that showed it', () async {
    final photoId = (await data(Col.tickets, rec.ticketIds[0]))['photoIds'][0] as String;
    await del.photo(by: admin, photoId: photoId);
    expect(await exists(Col.photos, photoId), isFalse);
    for (final id in rec.ticketIds.take(2)) {
      expect((await data(Col.tickets, id))['photoIds'], isEmpty);
    }
    final r = Reception.fromMap(rec.id, await data(Col.receptions, rec.id));
    expect(r.lines.first.photoIds, isEmpty);
    expect((await deletions()).single.ticketIds, rec.ticketIds.take(2).toList());
  });

  test('reference, agent, user', () async {
    final refs = await db.collection(Col.productRefs).get();
    await del.productRef(by: admin, docId: refs.docs.first.id);
    expect(await exists(Col.productRefs, refs.docs.first.id), isFalse);

    final sh = await FirestoreShipmentService(db).create(
        by: yacine, bonNumber: 'B-9', date: DateTime(2026, 5, 2), agent: agent, ticketIds: [rec.ticketIds[0]]);
    await del.agent(by: admin, agentId: sh.agent.id);
    expect(await exists(Col.soficlefAgents, sh.agent.id), isFalse);
    expect(Shipment.fromMap('B-9', await data(Col.shipments, 'B-9')).agent.fullName, 'Karim Benali');

    await db.collection(Col.users).doc('u-yacine').set({'displayName': 'Yacine Meziane'});
    await del.user(by: admin, uid: 'u-yacine');
    expect(await exists(Col.users, 'u-yacine'), isFalse);
    expect(() => del.user(by: admin, uid: admin.uid), throwsWorkflow(WorkflowErrorCode.invalidInput));
    expect([for (final l in await deletions()) l.entityLabel], containsAll(['Karim Benali', 'Yacine Meziane']));
  });

  test('a bon cannot go while devices are still at SOFICLEF under it; a return can', () async {
    await FirestoreShipmentService(db).create(
        by: yacine,
        bonNumber: 'B-1',
        date: DateTime(2026, 5, 2),
        agent: agent,
        ticketIds: rec.ticketIds,
        scan: Uint8List.fromList([9]));
    await expectLater(
        del.shipment(by: admin, bonNumber: 'B-1'), throwsWorkflow(WorkflowErrorCode.invalidInput, bonBusyDetail));

    final ret = await FirestoreReturnService(db).create(
      by: yacine,
      docNumber: 'RT-7',
      date: DateTime(2026, 5, 10),
      agent: agent,
      bonNumbers: ['B-1'],
      units: [
        for (final id in rec.ticketIds)
          ReturnUnit(ticketId: id, bonNumber: 'B-1', ref: 'X', verdict: Verdict.repar),
      ],
      scans: [Uint8List.fromList([7])],
    );
    final scan = (await data(Col.shipments, 'B-1'))['scanPhotoId'] as String;
    await del.shipment(by: admin, bonNumber: 'B-1');
    expect(await exists(Col.shipments, 'B-1'), isFalse);
    expect(await exists(Col.photos, scan), isFalse);
    // Devices keep their cycle.
    final t = Ticket.fromMap(rec.ticketIds[0], await data(Col.tickets, rec.ticketIds[0]));
    expect((t.status, t.lastCycle!.bonNumber), (TicketStatus.ready, 'B-1'));

    final retScans = List<String>.from((await data(Col.returns, ret.id))['scanPhotoIds'] as List);
    await del.returnDoc(by: admin, returnId: ret.id);
    expect(await exists(Col.returns, ret.id), isFalse);
    expect(await exists(Col.photos, retScans.single), isFalse);
    expect(Ticket.fromMap(t.id, await data(Col.tickets, t.id)).status, TicketStatus.ready);
  });
}
