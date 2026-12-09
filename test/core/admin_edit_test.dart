import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/admin_edit.dart';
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
const boss = Actor(uid: 'u-admin', name: 'Le patron', role: UserRole.admin);
const agent = SoficlefAgent(id: '', firstName: 'Karim', lastName: 'Benali', phone: '0661000000');

const kamel = CustomerInput(
  name: 'Kamel Touati',
  phone: '0558471266',
  hasWhatsapp: true,
  wilaya: 16,
  commune: 'El Harrach',
);

Matcher throwsWorkflow(WorkflowErrorCode code, [String? detail]) => throwsA(
      isA<WorkflowError>().having((e) => e.code, 'code', code).having((e) => e.detail, 'detail', detail ?? anything),
    );

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreShipmentService shipments;
  late FirestoreReturnService returns;
  late FirestoreAdminEdit edit;
  late Reception rec;
  late List<String> ids; // 0..2 = DCD-771, 3..4 = DCD-791
  final sentAt = DateTime(2026, 11, 3);
  final backAt = DateTime(2026, 11, 20);
  final now = DateTime(2026, 12, 1, 9);

  Future<Map<String, dynamic>> data(String col, String id) async => (await db.collection(col).doc(id).get()).data()!;
  Future<bool> exists(String col, String id) async => (await db.collection(col).doc(id).get()).exists;
  Future<Ticket> ticket(String id) async => Ticket.fromMap(id, await data(Col.tickets, id));
  Future<Shipment> shipment(String bon) async => Shipment.fromMap(bon, await data(Col.shipments, bon));
  Future<Reception> reception() async => Reception.fromMap(rec.id, await data(Col.receptions, rec.id));

  Future<List<LogEntry>> edits() async {
    final q = await db.collection(Col.logs).where('action', isEqualTo: adminEditAction).get();
    return [for (final d in q.docs) LogEntry.fromMap(d.id, d.data())];
  }

  /// Stored counters of the order = counters recomputed from its devices.
  Future<void> expectCountsInSync() async {
    final actual = <String, int>{};
    for (final id in ids) {
      final t = await ticket(id);
      actual[t.status.wire] = (actual[t.status.wire] ?? 0) + 1;
      if (t.missing) actual[missingCountKey] = (actual[missingCountKey] ?? 0) + 1;
    }
    expect((await reception()).counts..removeWhere((_, v) => v == 0), actual);
  }

  /// A bon's lines, ids and counters agree with each other.
  Future<void> expectBonConsistent(String bon) async {
    final d = await data(Col.shipments, bon);
    final sh = Shipment.fromMap(bon, d);
    expect(d['unitCount'], sh.ticketIds.length);
    expect({for (final l in sh.lines) ...l.ticketIds}, sh.ticketIds.toSet());
    expect(d['status'], sh.returnedCount == sh.ticketIds.length ? 'closed' : 'open');
    for (final l in sh.lines) {
      for (final id in l.ticketIds) {
        expect((await ticket(id)).productRef, l.ref);
      }
    }
  }

  ReturnUnit unit(int i, Verdict v) =>
      ReturnUnit(ticketId: ids[i], bonNumber: 'B-1', ref: i < 3 ? 'DCD-771' : 'DCD-791', verdict: v);

  Future<ReturnDoc> ret(List<ReturnUnit> units, {String doc = 'RT-1'}) => returns.create(
        by: yacine,
        docNumber: doc,
        date: backAt,
        agent: agent,
        bonNumbers: const ['B-1'],
        units: units,
      );

  Future<void> ship(List<int> which, {String bon = 'B-1'}) => shipments.create(
      by: yacine, bonNumber: bon, date: sentAt, agent: agent, ticketIds: [for (final i in which) ids[i]]);

  setUp(() async {
    db = FakeFirebaseFirestore();
    final receptions = FirestoreReceptionService(db, clock: () => DateTime(2026, 11, 2));
    shipments = FirestoreShipmentService(db, clock: () => DateTime(2026, 11, 3));
    returns = FirestoreReturnService(db, clock: () => DateTime(2026, 11, 24, 10, 5));
    edit = FirestoreAdminEdit(db, clock: () => now);
    rec = await receptions.create(
      by: yacine,
      newCustomer: kamel,
      lines: const [
        ReceptionLineInput(ref: 'DCD-771', qty: 3, fault: 'ne tourne pas'),
        ReceptionLineInput(ref: 'DCD-791', qty: 2),
      ],
    );
    ids = rec.ticketIds;
  });

  test('only an admin', () async {
    await expectLater(
      edit.deviceInfo(by: yacine, ticketId: ids[0], productRef: 'X'),
      throwsWorkflow(WorkflowErrorCode.invalidInput, 'admin only'),
    );
    await expectLater(
      edit.deviceStatus(by: yacine, ticketId: ids[0], status: TicketStatus.ready, reason: 'x'),
      throwsWorkflow(WorkflowErrorCode.invalidInput, 'admin only'),
    );
    expect(await edits(), isEmpty);
  });

  group('device info', () {
    test('new reference: device, search, order lines, bon lines, return units, log', () async {
      await ship([0, 1, 2, 3, 4]);
      final r = await ret([unit(0, Verdict.repar)]);

      await edit.deviceInfo(by: boss, ticketId: ids[0], productRef: ' DCD-800 ', fault: 'ne tourne pas');

      final t = await ticket(ids[0]);
      expect(t.productRef, 'DCD-800');
      expect((await data(Col.tickets, ids[0]))['search'], contains('dcd-800'));
      expect(t.status, TicketStatus.ready, reason: 'the status is untouched');

      final lines = (await reception()).lines;
      expect([for (final l in lines) '${l.ref}×${l.qty}'], ['DCD-771×2', 'DCD-800×1', 'DCD-791×2']);
      expect(lines[1].fault, 'ne tourne pas');

      final sh = await shipment('B-1');
      expect({for (final l in sh.lines) l.ref: l.ticketIds.length}, {'DCD-771': 2, 'DCD-791': 2, 'DCD-800': 1});
      await expectBonConsistent('B-1');

      final units = ReturnDoc.fromMap(r.id, await data(Col.returns, r.id)).units;
      expect(units.single.ref, 'DCD-800');
      expect((await data(Col.productRefs, productRefDocId('DCD-800')))['count'], 1);

      final log = (await edits()).single;
      expect(log.data['kind'], EditKind.deviceInfo);
      expect(log.entityLabel, t.number);
      expect(log.changes, {
        'productRef': ['DCD-771', 'DCD-800'],
      });
      expect((await data(Col.tickets, ids[0]))['lastLogId'], log.id);
    });

    test('new fault only: the unit gets its own line; a photo is added', () async {
      await edit.deviceInfo(
        by: boss,
        ticketId: ids[3],
        productRef: 'DCD-791',
        fault: 'moteur grillé',
        newPhotos: [Uint8List.fromList(List.filled(64, 7))],
      );
      final t = await ticket(ids[3]);
      expect(t.fault, 'moteur grillé');
      expect(t.photoIds, hasLength(1));
      final photo = await data(Col.photos, t.photoIds.single);
      expect(photo['kind'], 'device');
      expect(photo['receptionId'], rec.id);
      final lines = (await reception()).lines;
      expect([for (final l in lines) '${l.ref}×${l.qty}:${l.fault}'],
          ['DCD-771×3:ne tourne pas', 'DCD-791×1:null', 'DCD-791×1:moteur grillé']);
      expect(lines.last.photoIds, t.photoIds);
      expect((await edits()).single.changes.keys, ['fault', 'photos']);
    });

    test('nothing changed: nothing written', () async {
      await edit.deviceInfo(by: boss, ticketId: ids[0], productRef: 'DCD-771', fault: 'ne tourne pas');
      expect(await edits(), isEmpty);
    });

    test('an empty reference is refused', () async {
      await expectLater(
        edit.deviceInfo(by: boss, ticketId: ids[0], productRef: '  '),
        throwsWorkflow(WorkflowErrorCode.invalidInput, 'productRef'),
      );
    });
  });

  group('forced status', () {
    test('a reason is required, and the same status is refused', () async {
      await expectLater(
        edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.ready, reason: ' '),
        throwsWorkflow(WorkflowErrorCode.invalidInput, 'reason'),
      );
      await expectLater(
        edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.received, reason: 'x'),
        throwsWorkflow(WorkflowErrorCode.invalidInput, 'same'),
      );
    });

    test('any status, outside the table; counters and log follow', () async {
      // received -> ready is not in the table.
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.ready, reason: 'réparé sur place');
      expect((await ticket(ids[0])).status, TicketStatus.ready);
      await expectCountsInSync();
      final log = (await edits()).single;
      expect(log.data, {'kind': EditKind.deviceStatus, 'reason': 'réparé sur place', 'from': 'received', 'to': 'ready'});
      expect(log.changes, {
        'status': ['received', 'ready'],
      });

      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.cancelled, reason: 'repris');
      expect((await ticket(ids[0])).cancelReason, 'repris');
      // cancelled is a dead end in the table.
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.received, reason: 'erreur');
      final t = await ticket(ids[0]);
      expect(t.status, TicketStatus.received);
      expect(t.cancelReason, isNull);
      await expectCountsInSync();
    });

    test('delivered by force records who and why', () async {
      await ship([0, 1, 2, 3, 4]);
      await ret([unit(0, Verdict.repar)]);
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.delivered, reason: 'remis hier');
      final t = await ticket(ids[0]);
      expect(t.status, TicketStatus.delivered);
      expect(t.outcome, TicketStatus.ready);
      expect(t.delivery?['to'], 'Kamel Touati');
      expect(t.delivery?['note'], 'remis hier');
      await expectCountsInSync();
    });

    test('"at SOFICLEF" needs a bon', () async {
      await expectLater(
        edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.atSoficlef, reason: 'x'),
        throwsWorkflow(WorkflowErrorCode.invalidInput, EditRefusal.noBon),
      );
    });

    test('out of SOFICLEF: the device counts as back on its bon', () async {
      await ship([0, 1]);
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.ready, reason: 'revenu sans papier');
      var sh = await shipment('B-1');
      expect(sh.returnedCount, 1);
      expect(sh.closed, isFalse);
      expect((await ticket(ids[0])).lastCycle?.returnedAt, now);
      await edit.deviceStatus(by: boss, ticketId: ids[1], status: TicketStatus.notRepaired, reason: 'idem');
      sh = await shipment('B-1');
      expect(sh.returnedCount, 2);
      expect(sh.closed, isTrue);
      await expectCountsInSync();
    });

    test('back to SOFICLEF: the verdict of the last trip is erased and the bon reopens', () async {
      await ship([0, 1]);
      await ret([unit(0, Verdict.repar), unit(1, Verdict.hg)]);
      expect((await shipment('B-1')).closed, isTrue);

      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.atSoficlef, reason: 'saisi par erreur');
      final t = await ticket(ids[0]);
      expect(t.status, TicketStatus.atSoficlef);
      expect(t.missing, isFalse);
      expect(t.currentBon, 'B-1');
      expect(t.lastCycle?.verdict, isNull);
      expect(t.lastCycle?.returnedAt, isNull);
      expect(t.lastCycle?.returnId, isNull);
      final sh = await shipment('B-1');
      expect(sh.returnedCount, 1);
      expect(sh.closed, isFalse);
      await expectCountsInSync();
    });

    test('NO LIVRE set and lifted by force', () async {
      await ship([0]);
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.atSoficlef, missing: true, reason: 'x');
      expect((await ticket(ids[0])).display, DisplayStatus.missing);
      await expectCountsInSync();
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.atSoficlef, reason: 'y');
      expect((await ticket(ids[0])).display, DisplayStatus.atSoficlef);
      expect((await shipment('B-1')).returnedCount, 0);
      await expectCountsInSync();
    });
  });

  group('bon', () {
    test('add devices: they leave with the bon, which reopens', () async {
      await ship([0]);
      await ret([unit(0, Verdict.repar)]);
      expect((await shipment('B-1')).closed, isTrue);

      await edit.bonAdd(by: boss, bonNumber: 'B-1', ticketIds: [ids[1], ids[3]]);

      for (final i in [1, 3]) {
        final t = await ticket(ids[i]);
        expect(t.status, TicketStatus.atSoficlef);
        expect(t.currentBon, 'B-1');
        expect(t.lastCycle?.n, 1);
        expect(t.lastCycle?.sentAt, sentAt, reason: 'the date of the bon');
      }
      final sh = await shipment('B-1');
      expect(sh.ticketIds, [ids[0], ids[1], ids[3]]);
      expect(sh.returnedCount, 1);
      expect(sh.closed, isFalse);
      await expectBonConsistent('B-1');
      await expectCountsInSync();
      final log = (await edits()).single;
      expect(log.data, {'kind': EditKind.bonAdd, 'bonNumber': 'B-1', 'units': 2});
      expect(log.ticketIds, [ids[1], ids[3]]);
    });

    test('add: only devices waiting to be sent, never twice', () async {
      await ship([0, 1]);
      await expectLater(
        edit.bonAdd(by: boss, bonNumber: 'B-1', ticketIds: [ids[0]]),
        throwsWorkflow(WorkflowErrorCode.invalidInput, 'already on bon'),
      );
      await ship([2], bon: 'B-2');
      await expectLater(
        edit.bonAdd(by: boss, bonNumber: 'B-1', ticketIds: [ids[2]]),
        throwsWorkflow(WorkflowErrorCode.stale),
      );
      await expectLater(
        edit.bonAdd(by: boss, bonNumber: 'B-404', ticketIds: [ids[3]]),
        throwsWorkflow(WorkflowErrorCode.notFound),
      );
    });

    test('remove a device: as if it had never left', () async {
      await ship([0, 1, 3]);
      await edit.bonRemove(by: boss, bonNumber: 'B-1', ticketIds: [ids[1]]);
      final t = await ticket(ids[1]);
      expect(t.status, TicketStatus.received);
      expect(t.cycles, isEmpty);
      expect(t.currentBon, isNull);
      expect((await data(Col.tickets, ids[1]))['cycleCount'], 0);
      expect((await shipment('B-1')).ticketIds, [ids[0], ids[3]]);
      await expectBonConsistent('B-1');
      await expectCountsInSync();
      expect((await edits()).single.data['kind'], EditKind.bonRemove);
    });

    test('remove on a second trip: back to "to resend"', () async {
      await ship([0, 1]);
      await ret([unit(0, Verdict.noRepar), unit(1, Verdict.repar)]);
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.toResend, reason: 'renvoi');
      await ship([0, 2], bon: 'B-2');
      await edit.bonRemove(by: boss, bonNumber: 'B-2', ticketIds: [ids[0]]);
      final t = await ticket(ids[0]);
      expect(t.status, TicketStatus.toResend);
      expect(t.cycles, hasLength(1));
      expect(t.currentBon, 'B-1');
      await expectBonConsistent('B-2');
      await expectCountsInSync();
    });

    test('remove: not a returned device, not the last one', () async {
      await ship([0, 1]);
      await ret([unit(0, Verdict.repar), unit(1, Verdict.noLivre)]);
      for (final i in [0, 1]) {
        await expectLater(
          edit.bonRemove(by: boss, bonNumber: 'B-1', ticketIds: [ids[i]]),
          throwsWorkflow(WorkflowErrorCode.invalidInput, EditRefusal.returned),
        );
      }
      await ship([2], bon: 'B-2');
      await expectLater(
        edit.bonRemove(by: boss, bonNumber: 'B-2', ticketIds: [ids[2]]),
        throwsWorkflow(WorkflowErrorCode.invalidInput, EditRefusal.lastUnit),
      );
    });

    test('date and agent: the bon and the cycles of its devices', () async {
      await ship([0, 1]);
      final agentId = (await shipment('B-1')).agent.id;
      final newDate = DateTime(2026, 11, 5);
      await edit.bonHeader(
        by: boss,
        bonNumber: 'B-1',
        newNumber: 'B-1',
        date: newDate,
        agent: const SoficlefAgent(id: '', firstName: 'Samir', lastName: 'Hadj', phone: '0550000000'),
      );
      final sh = await shipment('B-1');
      expect(sh.date, newDate);
      expect(sh.agent.fullName, 'Samir Hadj');
      expect(sh.agent.id, isNot(agentId));
      expect(await exists(Col.soficlefAgents, sh.agent.id), isTrue);
      expect((await ticket(ids[0])).lastCycle?.sentAt, newDate);
      expect((await edits()).single.changes.keys, ['date', 'agent']);
    });

    test('new number: the bon moves, cycles and return documents follow', () async {
      await ship([0, 1]);
      final r = await ret([unit(0, Verdict.repar)]);
      final before = await shipment('B-1');

      await edit.bonHeader(by: boss, bonNumber: 'B-1', newNumber: 'B-100', date: sentAt, agent: before.agent);

      expect(await exists(Col.shipments, 'B-1'), isFalse);
      final sh = await shipment('B-100');
      expect((await data(Col.shipments, 'B-100'))['bonNumber'], 'B-100');
      expect(sh.ticketIds, before.ticketIds);
      expect(sh.returnedCount, 1);
      expect(sh.createdBy, before.createdBy);
      final back = await ticket(ids[0]);
      expect(back.lastCycle?.bonNumber, 'B-100');
      expect(back.currentBon, 'B-100');
      expect((await ticket(ids[1])).currentBon, 'B-100');
      final doc = ReturnDoc.fromMap(r.id, await data(Col.returns, r.id));
      expect(doc.bonNumbers, ['B-100']);
      expect(doc.units.single.bonNumber, 'B-100');
      final log = (await edits()).single;
      expect(log.entityId, 'B-100');
      expect(log.changes, {
        'bonNumber': ['B-1', 'B-100'],
      });
    });

    test('a number already taken is refused; nothing changed is not logged', () async {
      await ship([0]);
      await ship([1], bon: 'B-2');
      final sh = await shipment('B-1');
      await expectLater(
        edit.bonHeader(by: boss, bonNumber: 'B-1', newNumber: 'B-2', date: sentAt, agent: sh.agent),
        throwsWorkflow(WorkflowErrorCode.duplicateBon, 'B-2'),
      );
      await edit.bonHeader(by: boss, bonNumber: 'B-1', newNumber: 'B-1', date: sentAt, agent: sh.agent);
      expect(await edits(), isEmpty);
    });
  });

  group('return', () {
    test('number and date follow in the cycles', () async {
      await ship([0, 1]);
      final r = await ret([unit(0, Verdict.repar), unit(1, Verdict.noLivre)]);
      final newDate = DateTime(2026, 11, 22);
      await edit.returnHeader(by: boss, returnId: r.id, docNumber: ' RT-9 ', date: newDate);
      final doc = ReturnDoc.fromMap(r.id, await data(Col.returns, r.id));
      expect(doc.docNumber, 'RT-9');
      expect(doc.date, newDate);
      final back = (await ticket(ids[0])).lastCycle!;
      expect(back.returnDocNumber, 'RT-9');
      expect(back.returnedAt, newDate);
      final missing = (await ticket(ids[1])).lastCycle!;
      expect(missing.returnDocNumber, 'RT-9');
      expect(missing.returnedAt, isNull, reason: 'NO LIVRE never came back');
      expect((await edits()).single.changes.keys, ['docNumber', 'date']);
    });

    test('verdict corrected while the device is still there: its status follows', () async {
      await ship([0, 1]);
      final r = await ret([unit(0, Verdict.repar), unit(1, Verdict.hg)]);
      await edit.returnVerdict(
          by: boss, returnId: r.id, ticketId: ids[0], verdict: Verdict.noRepar, intervention: 'CARTE ELECTRONIQUE');
      final t = await ticket(ids[0]);
      expect(t.status, TicketStatus.notRepaired);
      expect(t.lastCycle?.verdict, Verdict.noRepar);
      expect(t.lastCycle?.intervention, 'CARTE ELECTRONIQUE');
      expect(t.lastCycle?.returnedAt, backAt);
      final doc = ReturnDoc.fromMap(r.id, await data(Col.returns, r.id));
      expect(doc.units.first.verdict, Verdict.noRepar);
      expect((await shipment('B-1')).returnedCount, 2);
      await expectCountsInSync();
      final log = (await edits()).single;
      expect(log.data['from'], 'repar');
      expect(log.data['to'], 'norepar');
      expect(log.changes['status'], ['ready', 'not_repaired']);
    });

    test('NO LIVRE set and lifted: the bon and the counters follow', () async {
      await ship([0, 1]);
      final r = await ret([unit(0, Verdict.repar), unit(1, Verdict.noLivre)]);

      await edit.returnVerdict(by: boss, returnId: r.id, ticketId: ids[1], verdict: Verdict.echange);
      var t = await ticket(ids[1]);
      expect(t.status, TicketStatus.exchange);
      expect(t.missing, isFalse);
      expect(t.lastCycle?.returnedAt, backAt);
      expect((await shipment('B-1')).closed, isTrue);
      var raw = await data(Col.returns, r.id);
      expect([raw['receivedCount'], raw['missingCount']], [2, 0]);

      await edit.returnVerdict(by: boss, returnId: r.id, ticketId: ids[0], verdict: Verdict.noLivre);
      t = await ticket(ids[0]);
      expect(t.display, DisplayStatus.missing);
      expect(t.lastCycle?.returnedAt, isNull);
      final sh = await shipment('B-1');
      expect(sh.returnedCount, 1);
      expect(sh.closed, isFalse);
      raw = await data(Col.returns, r.id);
      expect([raw['receivedCount'], raw['missingCount']], [1, 1]);
      await expectCountsInSync();
    });

    test('once the device moved on, only the history is corrected', () async {
      await ship([0, 1]);
      final r = await ret([unit(0, Verdict.repar), unit(1, Verdict.hg)]);
      await edit.deviceStatus(by: boss, ticketId: ids[0], status: TicketStatus.delivered, reason: 'remis');

      await edit.returnVerdict(by: boss, returnId: r.id, ticketId: ids[0], verdict: Verdict.echange);
      final t = await ticket(ids[0]);
      expect(t.status, TicketStatus.delivered);
      expect(t.lastCycle?.verdict, Verdict.echange);
      await expectCountsInSync();

      await expectLater(
        edit.returnVerdict(by: boss, returnId: r.id, ticketId: ids[0], verdict: Verdict.noLivre),
        throwsWorkflow(WorkflowErrorCode.invalidInput, EditRefusal.movedOn),
      );
    });

    test('a device taken over by a later return cannot be corrected here', () async {
      await ship([0, 1]);
      final first = await ret([unit(0, Verdict.noLivre)]);
      await ret([unit(0, Verdict.repar)], doc: 'RT-2');
      await expectLater(
        edit.returnVerdict(by: boss, returnId: first.id, ticketId: ids[0], verdict: Verdict.hg),
        throwsWorkflow(WorkflowErrorCode.invalidInput, EditRefusal.superseded),
      );
      await expectLater(
        edit.returnVerdict(by: boss, returnId: first.id, ticketId: ids[4], verdict: Verdict.hg),
        throwsWorkflow(WorkflowErrorCode.notFound),
      );
    });
  });
}
