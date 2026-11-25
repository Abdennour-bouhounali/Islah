import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/log_writer.dart';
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
  late FirestoreTicketWorkflow wf;
  late Reception rec;

  Future<Ticket> ticket(String id) async {
    final s = await db.collection(Col.tickets).doc(id).get();
    return Ticket.fromMap(id, s.data()!);
  }

  Future<Map<String, int>> counts() async {
    final s = await db.collection(Col.receptions).doc(rec.id).get();
    return Reception.fromMap(rec.id, s.data()!).counts;
  }

  /// Counts recomputed from the tickets themselves, zero entries dropped.
  Future<Map<String, int>> actualCounts() async {
    final out = <String, int>{};
    for (final id in rec.ticketIds) {
      final t = await ticket(id);
      out[t.status.wire] = (out[t.status.wire] ?? 0) + 1;
      if (t.missing) out[missingCountKey] = (out[missingCountKey] ?? 0) + 1;
    }
    return out;
  }

  Future<void> expectCountsInSync() async {
    final stored = await counts();
    stored.removeWhere((_, v) => v == 0);
    expect(stored, await actualCounts());
  }

  Future<List<LogEntry>> logs(String action) async {
    final q = await db.collection(Col.logs).where('action', isEqualTo: action).get();
    return [for (final d in q.docs) LogEntry.fromMap(d.id, d.data())];
  }

  Future<void> expectLastLog(String ticketId, String action, Actor by) async {
    final t = (await db.collection(Col.tickets).doc(ticketId).get()).data()!;
    final r = (await db.collection(Col.receptions).doc(rec.id).get()).data()!;
    final log = await db.collection(Col.logs).doc(t['lastLogId'] as String).get();
    expect(log.exists, isTrue);
    final e = LogEntry.fromMap(log.id, log.data()!);
    expect(e.action, action);
    expect(e.by.uid, by.uid);
    expect(e.ticketIds, [ticketId]);
    expect((e.entityType, e.entityId, e.entityLabel), ('ticket', ticketId, t['number']));
    expect(t['updatedBy'], by.uid);
    expect(r['lastLogId'], log.id);
    expect(r['updatedBy'], by.uid);
  }

  /// Simulates a shipment + return, through TicketTransitions, so the counts stay coherent.
  Future<void> moveTo(String id, TicketStatus status, {bool missing = false}) async {
    await db.runTransaction((tx) async {
      final t = (await readTickets(tx, db, [id])).single;
      final logId = writeLog(tx, db,
          by: admin, action: 'test.move', entity: LogEntity(type: 'ticket', id: id, label: ''), ticketIds: [id]);
      final tr = TicketTransitions(tx, db, by: admin, logId: logId);
      tr.apply(t, expected: {TicketStatus.received}, to: TicketStatus.atSoficlef, missing: missing, fields: {
        'cycles': [
          {'n': 1, 'bonNumber': 'B-1', 'sentAt': Timestamp.now()},
        ],
        'currentBon': 'B-1',
      });
      tr.commit();
    });
    if (status == TicketStatus.atSoficlef) return;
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
    wf = FirestoreTicketWorkflow(db);
    rec = await FirestoreReceptionService(db, clock: () => DateTime(2026, 5)).create(
      by: admin,
      newCustomer: const CustomerInput(
          name: 'Kamel Touati', phone: '0558471266', hasWhatsapp: true, wilaya: 16, commune: 'El Harrach'),
      lines: const [ReceptionLineInput(ref: 'DCD-771', qty: 4)],
    );
  });

  group('check', () {
    test('ok: shopCheck ok on ticket and last cycle, status unchanged, logged', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.ready);
      await wf.check(by: yacine, ticketId: id, ok: true, note: '  ');
      final t = await ticket(id);
      expect(t.status, TicketStatus.ready);
      expect(t.shopCheck, 'ok');
      expect(t.lastCycle!.shopCheck, 'ok');
      expect(t.lastCycle!.bonNumber, 'B-1');
      final l = (await logs(LogAction.ticketCheck)).single;
      expect(l.data, {'ok': true, 'note': null});
      expect(l.changes, isEmpty);
      await expectLastLog(id, LogAction.ticketCheck, yacine);
      await expectCountsInSync();
    });

    test('ko: cycle ko + note, status -> to_resend, counts in sync', () async {
      final id = rec.ticketIds[1];
      await moveTo(id, TicketStatus.ready);
      await wf.check(by: yacine, ticketId: id, ok: false, note: ' still dead ');
      final t = await ticket(id);
      expect(t.status, TicketStatus.toResend);
      expect(t.shopCheck, isNull);
      expect(t.lastCycle!.shopCheck, 'ko');
      expect(t.lastCycle!.shopCheckNote, 'still dead');
      final l = (await logs(LogAction.ticketCheck)).single;
      expect(l.data, {'ok': false, 'note': 'still dead'});
      expect(l.changes, {
        'status': ['ready', 'to_resend'],
      });
      await expectLastLog(id, LogAction.ticketCheck, yacine);
      expect(await counts(), containsPair('to_resend', 1));
      expect(await counts(), containsPair('ready', 0));
      await expectCountsInSync();
    });

    test('stale: a ticket that is no longer ready is refused', () async {
      final id = rec.ticketIds[0];
      await moveTo(id, TicketStatus.ready);
      await wf.check(by: yacine, ticketId: id, ok: false);
      await expectLater(wf.check(by: yacine, ticketId: id, ok: false), throwsWorkflow(WorkflowErrorCode.stale));
      await expectLater(
          wf.check(by: yacine, ticketId: rec.ticketIds[1], ok: true), throwsWorkflow(WorkflowErrorCode.stale));
      expect(await logs(LogAction.ticketCheck), hasLength(1));
      await expectCountsInSync();
    });

    test('unknown ticket -> notFound', () async {
      await expectLater(wf.check(by: yacine, ticketId: 'nope', ok: true), throwsWorkflow(WorkflowErrorCode.notFound));
    });
  });

  group('resend', () {
    for (final from in [TicketStatus.notRepaired, TicketStatus.hg]) {
      test('${from.wire} -> to_resend, counts in sync, logged', () async {
        final id = rec.ticketIds[2];
        await moveTo(id, from);
        await wf.resend(by: yacine, ticketId: id, reason: 'paid repair');
        expect((await ticket(id)).status, TicketStatus.toResend);
        final l = (await logs(LogAction.ticketResend)).single;
        expect(l.changes, {
          'status': [from.wire, 'to_resend'],
        });
        expect(l.data, {'reason': 'paid repair'});
        await expectLastLog(id, LogAction.ticketResend, yacine);
        await expectCountsInSync();
      });
    }

    test('refused from ready, received and at_soficlef', () async {
      await moveTo(rec.ticketIds[0], TicketStatus.ready);
      await moveTo(rec.ticketIds[1], TicketStatus.atSoficlef);
      for (final id in rec.ticketIds.take(3)) {
        await expectLater(wf.resend(by: yacine, ticketId: id), throwsWorkflow(WorkflowErrorCode.stale));
      }
      expect(await logs(LogAction.ticketResend), isEmpty);
      await expectCountsInSync();
    });
  });

  group('cancel', () {
    test('received -> cancelled with reason, counts in sync, logged', () async {
      final id = rec.ticketIds[3];
      await wf.cancel(by: yacine, ticketId: id, reason: ' took it back ');
      final t = await ticket(id);
      expect(t.status, TicketStatus.cancelled);
      expect(t.cancelReason, 'took it back');
      final l = (await logs(LogAction.ticketCancel)).single;
      expect(l.changes, {
        'status': ['received', 'cancelled'],
      });
      await expectLastLog(id, LogAction.ticketCancel, yacine);
      expect(await counts(), {'received': 3, 'cancelled': 1});
      await expectCountsInSync();
      // The document is still there: nothing is ever deleted.
      expect((await db.collection(Col.tickets).get()).size, 4);
    });

    test('second cancel and cancel after shipment are refused', () async {
      await wf.cancel(by: yacine, ticketId: rec.ticketIds[0], reason: 'x');
      await expectLater(
          wf.cancel(by: yacine, ticketId: rec.ticketIds[0], reason: 'x'), throwsWorkflow(WorkflowErrorCode.stale));
      await moveTo(rec.ticketIds[1], TicketStatus.atSoficlef);
      await expectLater(
          wf.cancel(by: yacine, ticketId: rec.ticketIds[1], reason: 'x'), throwsWorkflow(WorkflowErrorCode.stale));
      expect(await logs(LogAction.ticketCancel), hasLength(1));
      await expectCountsInSync();
    });

    test('blank reason -> invalidInput', () async {
      await expectLater(
          wf.cancel(by: yacine, ticketId: rec.ticketIds[0], reason: '  '), throwsWorkflow(WorkflowErrorCode.invalidInput));
      expect((await ticket(rec.ticketIds[0])).status, TicketStatus.received);
    });
  });

  group('TicketTransitions', () {
    test('illegal transitions are refused with invalidTransition, before any write', () async {
      for (final (from, to) in [
        (TicketStatus.received, TicketStatus.ready),
        (TicketStatus.received, TicketStatus.delivered),
        (TicketStatus.received, TicketStatus.toResend),
        (TicketStatus.received, TicketStatus.received),
      ]) {
        await expectLater(
          db.runTransaction((tx) async {
            final t = (await readTickets(tx, db, [rec.ticketIds[0]])).single;
            TicketTransitions(tx, db, by: yacine, logId: 'l').apply(t, expected: {from}, to: to);
          }),
          throwsWorkflow(WorkflowErrorCode.invalidTransition),
        );
      }
      expect((await ticket(rec.ticketIds[0])).status, TicketStatus.received);
      await expectCountsInSync();
    });

    test('status not in expected -> stale', () async {
      await expectLater(
        db.runTransaction((tx) async {
          final t = (await readTickets(tx, db, [rec.ticketIds[0]])).single;
          TicketTransitions(tx, db, by: yacine, logId: 'l')
              .apply(t, expected: {TicketStatus.toResend}, to: TicketStatus.atSoficlef);
        }),
        throwsWorkflow(WorkflowErrorCode.stale),
      );
    });

    test('many tickets in one transaction: one aggregated reception update, missing kept in sync', () async {
      late String logId;
      await db.runTransaction((tx) async {
        final ts = await readTickets(tx, db, rec.ticketIds.take(3));
        logId = writeLog(tx, db,
            by: yacine,
            action: LogAction.shipmentCreate,
            entity: const LogEntity(type: 'shipment', id: 'B-9', label: 'B-9'),
            ticketIds: [for (final t in ts) t.id]);
        final tr = TicketTransitions(tx, db, by: yacine, logId: logId);
        for (final t in ts) {
          tr.apply(t,
              expected: {TicketStatus.received, TicketStatus.toResend},
              to: TicketStatus.atSoficlef,
              fields: {'currentBon': 'B-9'});
        }
        tr.commit();
      });
      expect(await counts(), {'received': 1, 'at_soficlef': 3});
      for (final id in rec.ticketIds.take(3)) {
        final t = (await db.collection(Col.tickets).doc(id).get()).data()!;
        expect(t['lastLogId'], logId);
        expect(t['currentBon'], 'B-9');
      }

      // NO LIVRE on two of them: status unchanged, missing flips.
      await db.runTransaction((tx) async {
        final ts = await readTickets(tx, db, rec.ticketIds.take(2));
        final tr = TicketTransitions(tx, db, by: yacine, logId: 'l2');
        final changes = [for (final t in ts) tr.apply(t, expected: {TicketStatus.atSoficlef}, missing: true)];
        expect(changes.first, {
          'missing': [false, true],
        });
        tr.commit();
      });
      expect(await counts(), {'received': 1, 'at_soficlef': 3, 'missing': 2});
      await expectCountsInSync();

      // One comes back REPAR later: leaving at_soficlef clears missing.
      await db.runTransaction((tx) async {
        final t = (await readTickets(tx, db, [rec.ticketIds[0]])).single;
        final tr = TicketTransitions(tx, db, by: yacine, logId: 'l3');
        final changes = tr.apply(t, expected: {TicketStatus.atSoficlef}, to: TicketStatus.ready);
        expect(changes, {
          'status': ['at_soficlef', 'ready'],
          'missing': [true, false],
        });
        tr.commit();
      });
      expect((await ticket(rec.ticketIds[0])).missing, isFalse);
      expect(await counts(), {'received': 1, 'at_soficlef': 2, 'missing': 1, 'ready': 1});
      await expectCountsInSync();
    });

    test('the same ticket twice in one transaction is a programming error', () async {
      await expectLater(
        db.runTransaction((tx) async {
          final t = (await readTickets(tx, db, [rec.ticketIds[0]])).single;
          final tr = TicketTransitions(tx, db, by: yacine, logId: 'l');
          tr.apply(t, expected: {TicketStatus.received}, to: TicketStatus.atSoficlef);
          tr.apply(t, expected: {TicketStatus.received}, to: TicketStatus.atSoficlef);
        }),
        throwsStateError,
      );
    });
  });
}
