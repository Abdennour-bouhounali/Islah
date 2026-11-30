import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/handover_contracts.dart';
import 'package:islah/core/data/handover_service_impl.dart';
import 'package:islah/core/data/log_writer.dart';
import 'package:islah/core/data/offline_write.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/ticket_transitions.dart';
import 'package:islah/core/data/ticket_workflow_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

const yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);
const admin = Actor(uid: 'u-admin', name: 'Admin', role: UserRole.admin);

Matcher throwsWorkflow(WorkflowErrorCode code) =>
    throwsA(isA<WorkflowError>().having((e) => e.code, 'code', code));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreHandoverService service;
  late Reception rec;

  Future<Ticket> ticket(String id) async {
    final s = await db.collection(Col.tickets).doc(id).get();
    return Ticket.fromMap(id, s.data()!);
  }

  Future<Map<String, dynamic>> raw(String id) async => (await db.collection(Col.tickets).doc(id).get()).data()!;

  Future<List<LogEntry>> logs(String action) async {
    final q = await db.collection(Col.logs).where('action', isEqualTo: action).get();
    return [for (final d in q.docs) LogEntry.fromMap(d.id, d.data())];
  }

  /// Stored reception counters must equal the counters recomputed from the tickets.
  Future<void> expectCountsInSync() async {
    final s = await db.collection(Col.receptions).doc(rec.id).get();
    final stored = Reception.fromMap(rec.id, s.data()!).counts..removeWhere((_, v) => v == 0);
    final actual = <String, int>{};
    for (final id in rec.ticketIds) {
      final t = await ticket(id);
      actual[t.status.wire] = (actual[t.status.wire] ?? 0) + 1;
      if (t.missing) actual[missingCountKey] = (actual[missingCountKey] ?? 0) + 1;
    }
    expect(stored, actual);
  }

  /// received -> at_soficlef -> [status], through TicketTransitions.
  Future<void> moveTo(String id, TicketStatus status) async {
    await db.runTransaction((tx) async {
      final t = (await readTickets(tx, db, [id])).single;
      final logId = writeLog(tx, db,
          by: admin, action: 'test.move', entity: LogEntity(type: 'ticket', id: id, label: ''), ticketIds: [id]);
      final tr = TicketTransitions(tx, db, by: admin, logId: logId);
      tr.apply(t, expected: {TicketStatus.received}, to: TicketStatus.atSoficlef, fields: {
        'cycles': [
          {'n': 1, 'bonNumber': 'B-1', 'sentAt': Timestamp.now()},
        ],
        'currentBon': 'B-1',
      });
      tr.commit();
    });
    await db.runTransaction((tx) async {
      final t = (await readTickets(tx, db, [id])).single;
      final logId = writeLog(tx, db,
          by: admin, action: 'test.move', entity: LogEntity(type: 'ticket', id: id, label: ''), ticketIds: [id]);
      final tr = TicketTransitions(tx, db, by: admin, logId: logId);
      tr.apply(t, expected: {TicketStatus.atSoficlef}, to: status);
      tr.commit();
    });
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = FirestoreHandoverService(db);
    rec = await FirestoreReceptionService(db, clock: () => DateTime(2026, 5)).create(
      by: admin,
      newCustomer: const CustomerInput(
          name: 'Kamel Touati', phone: '0558471266', hasWhatsapp: true, wilaya: 16, commune: 'El Harrach'),
      lines: const [ReceptionLineInput(ref: 'DCD-771', qty: 4)],
    );
  });

  group('notify', () {
    test('sets notifiedAt / notifiedVia on every ticket, status unchanged, one log line', () async {
      final ids = rec.ticketIds.sublist(0, 3);
      await moveTo(ids[0], TicketStatus.ready);
      await moveTo(ids[1], TicketStatus.exchange);
      await moveTo(ids[2], TicketStatus.hg);

      await service.notify(by: yacine, ticketIds: ids, via: NotifyVia.whatsapp);

      for (final id in ids) {
        final t = await ticket(id);
        expect(t.notifiedVia, 'whatsapp');
        expect(t.notifiedAt, isNotNull);
      }
      expect((await ticket(ids[0])).status, TicketStatus.ready);
      expect((await ticket(ids[2])).status, TicketStatus.hg);
      final l = (await logs(LogAction.ticketNotify)).single;
      expect(l.by.uid, yacine.uid);
      expect(l.ticketIds, ids);
      expect(l.data, {'via': 'whatsapp', 'units': 3});
      // Three devices of one order: the line is about the order.
      expect((l.entityType, l.entityId, l.entityLabel), ('reception', rec.id, '${rec.number} (×3)'));
      for (final id in ids) {
        expect((await raw(id))['lastLogId'], l.id);
      }
      await expectCountsInSync();
    });

    test('one or two devices are labelled with their own numbers', () async {
      final ids = rec.ticketIds.sublist(0, 2);
      for (final id in ids) {
        await moveTo(id, TicketStatus.ready);
      }
      await service.notify(by: yacine, ticketIds: ids, via: NotifyVia.phone);
      final l = (await logs(LogAction.ticketNotify)).single;
      expect(l.entityType, 'ticket');
      expect(l.entityLabel, '${rec.number}-1, ${rec.number}-2');
      expect(l.data['via'], 'phone');
    });

    test('a device that is not waiting for handover is stale, and nothing is written', () async {
      final ids = rec.ticketIds.sublist(0, 2);
      await moveTo(ids[0], TicketStatus.ready);
      // ids[1] is still `received`.
      await expectLater(
          service.notify(by: yacine, ticketIds: ids, via: NotifyVia.phone), throwsWorkflow(WorkflowErrorCode.stale));
      expect((await ticket(ids[0])).notifiedAt, isNull);
      expect(await logs(LogAction.ticketNotify), isEmpty);
    });

    test('no ticket: invalid input', () {
      expect(() => service.notify(by: yacine, ticketIds: const [], via: NotifyVia.phone),
          throwsWorkflow(WorkflowErrorCode.invalidInput));
    });
  });

  group('deliver', () {
    test('status -> delivered, outcome and delivery saved, counts in sync, one log line', () async {
      final ids = rec.ticketIds.sublist(0, 3);
      await moveTo(ids[0], TicketStatus.ready);
      await moveTo(ids[1], TicketStatus.notRepaired);
      await moveTo(ids[2], TicketStatus.avoir);

      await service.deliver(
        by: yacine,
        ticketIds: [...ids, ids[0]], // a duplicate id is delivered once
        mode: DeliveryMode.shipped,
        to: '  Lyes Kaci ',
        note: ' Yalidine ',
      );

      final outcomes = ['ready', 'not_repaired', 'avoir'];
      for (var i = 0; i < ids.length; i++) {
        final t = await ticket(ids[i]);
        expect(t.status, TicketStatus.delivered);
        expect(t.outcome!.wire, outcomes[i]);
        expect(t.delivery!['mode'], 'shipped');
        expect(t.delivery!['to'], 'Lyes Kaci');
        expect(t.delivery!['note'], 'Yalidine');
        expect(t.delivery!['at'], isA<Timestamp>());
        expect((t.delivery!['by'] as Map)['uid'], yacine.uid);
        expect(t.updatedBy, yacine.uid);
      }
      final l = (await logs(LogAction.ticketDeliver)).single;
      expect(l.ticketIds, ids);
      expect(l.data['to'], 'Lyes Kaci');
      expect(l.data['mode'], 'shipped');
      expect(l.data['units'], 3);
      expect(l.data['outcomes'], {ids[0]: 'ready', ids[1]: 'not_repaired', ids[2]: 'avoir'});
      expect((await ticket(rec.ticketIds[3])).status, TicketStatus.received);
      await expectCountsInSync();
    });

    test('part of an order can be delivered, the rest stays', () async {
      final ids = rec.ticketIds.sublist(0, 2);
      for (final id in ids) {
        await moveTo(id, TicketStatus.ready);
      }
      await service.deliver(by: yacine, ticketIds: [ids[0]], mode: DeliveryMode.pickup, to: 'Kamel Touati');
      expect((await ticket(ids[0])).status, TicketStatus.delivered);
      expect((await ticket(ids[0])).delivery!['note'], isNull);
      expect((await ticket(ids[1])).status, TicketStatus.ready);
      await expectCountsInSync();
    });

    test('already delivered by someone else: stale, nothing changes', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.ready);
      await service.deliver(by: admin, ticketIds: [id], mode: DeliveryMode.pickup, to: 'A');
      await expectLater(service.deliver(by: yacine, ticketIds: [id], mode: DeliveryMode.pickup, to: 'B'),
          throwsWorkflow(WorkflowErrorCode.stale));
      expect((await ticket(id)).delivery!['to'], 'A');
      expect(await logs(LogAction.ticketDeliver), hasLength(1));
    });

    test('a device still at SOFICLEF cannot be delivered', () async {
      final id = rec.ticketIds[0];
      await expectLater(service.deliver(by: yacine, ticketIds: [id], mode: DeliveryMode.pickup, to: 'A'),
          throwsWorkflow(WorkflowErrorCode.stale));
    });

    test('blank receiver or no ticket: invalid input', () {
      expect(() => service.deliver(by: yacine, ticketIds: ['x'], mode: DeliveryMode.pickup, to: '  '),
          throwsWorkflow(WorkflowErrorCode.invalidInput));
      expect(() => service.deliver(by: yacine, ticketIds: const [], mode: DeliveryMode.pickup, to: 'A'),
          throwsWorkflow(WorkflowErrorCode.invalidInput));
    });
  });

  group('reopen', () {
    test('delivered -> to_resend, test and notification cleared, delivery kept, logged', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.ready);
      await FirestoreTicketWorkflow(db).check(by: yacine, ticketId: id, ok: true);
      await service.notify(by: yacine, ticketIds: [id], via: NotifyVia.phone);
      await service.deliver(by: yacine, ticketIds: [id], mode: DeliveryMode.pickup, to: 'Kamel Touati');

      await service.reopen(by: admin, ticketId: id, reason: ' التشغيل يتوقف ');

      final t = await ticket(id);
      expect(t.status, TicketStatus.toResend);
      expect(t.shopCheck, isNull);
      expect(t.notifiedAt, isNull);
      expect(t.notifiedVia, isNull);
      expect(t.delivery!['to'], 'Kamel Touati');
      expect(t.outcome, TicketStatus.ready);
      expect(t.cycles, hasLength(1));
      final l = (await logs(LogAction.ticketReopen)).single;
      expect(l.by.uid, admin.uid);
      expect(l.data, {'reason': 'التشغيل يتوقف'});
      expect(l.changes, {
        'status': ['delivered', 'to_resend'],
      });
      expect(l.entityLabel, '${rec.number}-1');
      await expectCountsInSync();
    });

    test('a reason is required, and only a delivered device can be reopened', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.ready);
      expect(() => service.reopen(by: yacine, ticketId: id, reason: '  '),
          throwsWorkflow(WorkflowErrorCode.invalidInput));
      await expectLater(
          service.reopen(by: yacine, ticketId: id, reason: 'x'), throwsWorkflow(WorkflowErrorCode.stale));
      expect(await logs(LogAction.ticketReopen), isEmpty);
    });
  });

  group('resend', () {
    test('clears what the customer was told about the round that ended', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.hg);
      await service.notify(by: yacine, ticketIds: [id], via: NotifyVia.whatsapp);
      await FirestoreTicketWorkflow(db).resend(by: yacine, ticketId: id);
      final t = await ticket(id);
      expect(t.status, TicketStatus.toResend);
      expect(t.notifiedAt, isNull);
      expect(t.notifiedVia, isNull);
    });
  });

  group('offline', () {
    late SyncMonitor monitor;
    late bool online;

    setUp(() {
      online = false;
      monitor = SyncMonitor();
      final runner = WriteRunner(db, isOnline: () => online, monitor: monitor);
      service = FirestoreHandoverService(db, runner: runner);
    });

    test('deliver is queued as one batch: change, counters and log line together', () async {
      final ids = rec.ticketIds.sublist(0, 2);
      for (final id in ids) {
        await moveTo(id, TicketStatus.ready);
      }
      final pendingSeen = <int>[];
      monitor.pending.addListener(() => pendingSeen.add(monitor.pending.value));

      await service.deliver(by: yacine, ticketIds: ids, mode: DeliveryMode.pickup, to: 'Kamel Touati');
      await monitor.settled;

      expect(pendingSeen, [1, 0]);
      for (final id in ids) {
        expect((await ticket(id)).status, TicketStatus.delivered);
      }
      final l = (await logs(LogAction.ticketDeliver)).single;
      expect(l.ticketIds, ids);
      expect((await raw(ids[0]))['lastLogId'], l.id);
      await expectCountsInSync();
    });

    test('the stale check still applies to what the phone knows', () async {
      final id = rec.ticketIds[0];
      await expectLater(service.deliver(by: yacine, ticketIds: [id], mode: DeliveryMode.pickup, to: 'A'),
          throwsWorkflow(WorkflowErrorCode.stale));
      expect(monitor.pending.value, 0);
      expect(await logs(LogAction.ticketDeliver), isEmpty);
    });

    test('shop test, notify and reopen work offline too', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.ready);
      final wf = FirestoreTicketWorkflow(db, runner: WriteRunner(db, isOnline: () => online, monitor: monitor));
      await wf.check(by: yacine, ticketId: id, ok: true);
      await service.notify(by: yacine, ticketIds: [id], via: NotifyVia.phone);
      await service.deliver(by: yacine, ticketIds: [id], mode: DeliveryMode.pickup, to: 'A');
      await service.reopen(by: yacine, ticketId: id, reason: 'still broken');
      await monitor.settled;
      expect((await ticket(id)).status, TicketStatus.toResend);
      expect(monitor.pending.value, 0);
      await expectCountsInSync();
    });
  });

  group('SyncMonitor', () {
    test('a refused queued write is reported and no longer pending', () async {
      final monitor = SyncMonitor();
      final refused = <Object>[];
      monitor.refused.listen(refused.add);
      monitor.track(Future<void>.error(StateError('denied')));
      expect(monitor.pending.value, 1);
      await monitor.settled;
      await Future<void>.delayed(Duration.zero);
      expect(monitor.pending.value, 0);
      expect(refused, hasLength(1));
    });
  });
}
