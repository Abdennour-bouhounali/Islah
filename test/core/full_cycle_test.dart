import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/return_service_impl.dart';
import 'package:islah/core/data/shipment_service_impl.dart';
import 'package:islah/core/data/ticket_transitions.dart';
import 'package:islah/core/data/ticket_workflow_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

const yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);
const agent = SoficlefAgent(id: '', firstName: 'Karim', lastName: 'Benali', phone: '0661000000');

/// The blueprint scenario: one customer brings 5 × DCD-771 and 2 × DCD-791,
/// all go to SOFICLEF, come back with mixed verdicts, one REPAR device fails
/// the shop test and goes on a second trip.
void main() {
  test('reception -> ship -> return -> shop check -> second shipment -> second return', () async {
    final db = FakeFirebaseFirestore();
    final receptions = FirestoreReceptionService(db, clock: () => DateTime(2026, 11, 2));
    final shipments = FirestoreShipmentService(db, clock: () => DateTime(2026, 11, 3));
    final returns = FirestoreReturnService(db, clock: () => DateTime(2026, 11, 20));
    final workflow = FirestoreTicketWorkflow(db);

    Future<Map<String, dynamic>> data(String col, String id) async => (await db.collection(col).doc(id).get()).data()!;
    Future<Ticket> ticket(String id) async => Ticket.fromMap(id, await data(Col.tickets, id));

    final rec = await receptions.create(
      by: yacine,
      newCustomer: const CustomerInput(
        name: 'Kamel Touati',
        phone: '0558471266',
        hasWhatsapp: true,
        wilaya: 16,
        commune: 'El Harrach',
      ),
      lines: const [
        ReceptionLineInput(ref: 'DCD-771', qty: 5),
        ReceptionLineInput(ref: 'DCD-791', qty: 2),
      ],
    );
    final ids = rec.ticketIds;
    final a = ids.sublist(0, 5);
    final b = ids.sublist(5);

    Future<Map<String, int>> counts() async =>
        Reception.fromMap(rec.id, await data(Col.receptions, rec.id)).counts..removeWhere((_, v) => v == 0);

    /// Stored counts equal counts recomputed from the tickets.
    Future<void> expectCountsInSync() async {
      final actual = <String, int>{};
      for (final id in ids) {
        final t = await ticket(id);
        actual[t.status.wire] = (actual[t.status.wire] ?? 0) + 1;
        if (t.missing) actual[missingCountKey] = (actual[missingCountKey] ?? 0) + 1;
      }
      expect(await counts(), actual);
    }

    /// The operation just done left one log line, named by every document it touched.
    Future<void> expectLogged(
      String action, {
      required List<String> tickets,
      List<String> bons = const [],
      String? returnId,
    }) async {
      final logId = (await data(Col.tickets, tickets.first))['lastLogId'] as String;
      final log = LogEntry.fromMap(logId, await data(Col.logs, logId));
      expect(log.action, action);
      expect(log.by.uid, yacine.uid);
      expect(log.ticketIds.toSet(), containsAll(tickets));
      for (final id in tickets) {
        expect((await data(Col.tickets, id))['lastLogId'], logId, reason: 'ticket $id');
      }
      expect((await data(Col.receptions, rec.id))['lastLogId'], logId, reason: 'reception');
      for (final bon in bons) {
        expect((await data(Col.shipments, bon))['lastLogId'], logId, reason: 'shipment $bon');
      }
      if (returnId != null) expect((await data(Col.returns, returnId))['lastLogId'], logId, reason: 'return');
      await expectCountsInSync();
    }

    await expectLogged(LogAction.receptionCreate, tickets: ids);
    expect(await counts(), {'received': 7});

    // ---- 1. ship all seven on bon 35417 -------------------------------------
    final firstSent = DateTime(2026, 11, 3);
    final sh1 = await shipments.create(by: yacine, bonNumber: '35417', date: firstSent, agent: agent, ticketIds: ids);
    expect(sh1.lines.map((l) => (l.ref, l.qty)), [('DCD-771', 5), ('DCD-791', 2)]);
    await expectLogged(LogAction.shipmentCreate, tickets: ids, bons: ['35417']);
    expect(await counts(), {'at_soficlef': 7});

    // ---- 2. first return, mixed verdicts --------------------------------------
    final firstBack = DateTime(2026, 11, 20);
    ReturnUnit u(String id, String bon, Verdict v) =>
        ReturnUnit(ticketId: id, bonNumber: bon, ref: a.contains(id) ? 'DCD-771' : 'DCD-791', verdict: v);
    final r1 = await returns.create(
      by: yacine,
      docNumber: '034196',
      date: firstBack,
      agent: sh1.agent,
      bonNumbers: const ['35417'],
      units: [
        u(a[0], '35417', Verdict.repar),
        u(a[1], '35417', Verdict.repar),
        u(a[2], '35417', Verdict.repar),
        u(a[3], '35417', Verdict.noRepar),
        u(a[4], '35417', Verdict.noLivre),
        u(b[0], '35417', Verdict.hg),
        u(b[1], '35417', Verdict.echange),
      ],
    );
    await expectLogged(LogAction.returnCreate, tickets: ids, bons: ['35417'], returnId: r1.id);
    expect(await counts(), {'ready': 3, 'not_repaired': 1, 'at_soficlef': 1, 'missing': 1, 'hg': 1, 'exchange': 1});
    var bon1 = Shipment.fromMap('35417', await data(Col.shipments, '35417'));
    expect(bon1.returnedCount, 6);
    expect(bon1.closed, isFalse);

    // ---- 3. shop check: a[0] works, a[1] still broken -------------------------
    await workflow.check(by: yacine, ticketId: a[0], ok: true);
    await expectLogged(LogAction.ticketCheck, tickets: [a[0]]);
    await workflow.check(by: yacine, ticketId: a[1], ok: false, note: 'ne tourne pas');
    await expectLogged(LogAction.ticketCheck, tickets: [a[1]]);
    expect((await ticket(a[1])).status, TicketStatus.toResend);

    // Customer agrees to send the NO REPAR device again.
    await workflow.resend(by: yacine, ticketId: a[3], reason: 'payant');
    await expectLogged(LogAction.ticketResend, tickets: [a[3]]);

    // ---- 4. second shipment: cycle 2, first cycle intact ----------------------
    final secondSent = DateTime(2026, 11, 22);
    await shipments.create(by: yacine, bonNumber: '35502', date: secondSent, agent: sh1.agent, ticketIds: [a[1], a[3]]);
    await expectLogged(LogAction.shipmentCreate, tickets: [a[1], a[3]], bons: ['35502']);
    for (final id in [a[1], a[3]]) {
      final t = await ticket(id);
      expect(t.status, TicketStatus.atSoficlef);
      expect(t.cycleCount, 2);
      expect((await data(Col.tickets, id))['cycleCount'], 2);
      expect(t.currentBon, '35502');
      expect(t.shopCheck, isNull);
      final c1 = t.cycles[0];
      expect(c1.n, 1);
      expect(c1.bonNumber, '35417');
      expect(c1.sentAt, firstSent);
      expect(c1.returnedAt, firstBack);
      expect(c1.returnId, r1.id);
      final c2 = t.cycles[1];
      expect(c2.n, 2);
      expect(c2.bonNumber, '35502');
      expect(c2.sentAt, secondSent);
      expect(c2.returnedAt, isNull);
      expect(c2.verdict, isNull);
    }
    expect((await ticket(a[1])).cycles[0].verdict, Verdict.repar);
    expect((await ticket(a[1])).cycles[0].shopCheck, 'ko');
    expect((await ticket(a[1])).cycles[0].shopCheckNote, 'ne tourne pas');
    expect((await ticket(a[3])).cycles[0].verdict, Verdict.noRepar);

    // A device still on cycle 1 cannot be returned under the new bon.
    await expectLater(
      returns.create(
        by: yacine,
        docNumber: 'X',
        date: firstBack,
        agent: sh1.agent,
        bonNumbers: const [],
        units: [u(a[4], '35502', Verdict.repar)],
      ),
      throwsA(isA<WorkflowError>().having((e) => e.code, 'code', WorkflowErrorCode.invalidInput)),
    );
    // Nor a device on cycle 2 under its old bon.
    await expectLater(
      returns.create(
        by: yacine,
        docNumber: 'X',
        date: firstBack,
        agent: sh1.agent,
        bonNumbers: const [],
        units: [u(a[1], '35417', Verdict.repar)],
      ),
      throwsA(isA<WorkflowError>().having((e) => e.code, 'code', WorkflowErrorCode.invalidInput)),
    );

    // ---- 5. second return: both bons, the missing device finally arrives -------
    final secondBack = DateTime(2026, 12, 5);
    final r2 = await returns.create(
      by: yacine,
      docNumber: '',
      date: secondBack,
      agent: sh1.agent,
      bonNumbers: const ['35502', '35417'],
      units: [u(a[1], '35502', Verdict.repar), u(a[3], '35502', Verdict.avoir), u(a[4], '35417', Verdict.repar)],
    );
    expect(r2.docNumber, 'RT-261120-0000');
    await expectLogged(LogAction.returnCreate, tickets: [a[1], a[3], a[4]], bons: ['35417', '35502'], returnId: r2.id);
    expect(await counts(), {'ready': 4, 'avoir': 1, 'hg': 1, 'exchange': 1});

    bon1 = Shipment.fromMap('35417', await data(Col.shipments, '35417'));
    expect(bon1.returnedCount, 7);
    expect(bon1.closed, isTrue);
    final bon2 = Shipment.fromMap('35502', await data(Col.shipments, '35502'));
    expect(bon2.returnedCount, 2);
    expect(bon2.closed, isTrue);

    final t1 = await ticket(a[1]);
    expect(t1.cycles[0].returnedAt, firstBack);
    expect(t1.cycles[0].sentAt, firstSent);
    expect(t1.cycles[1].returnedAt, secondBack);
    expect(t1.cycles[1].verdict, Verdict.repar);
    expect(t1.cycles[1].returnId, r2.id);
    final t4 = await ticket(a[4]);
    expect(t4.missing, isFalse);
    expect(t4.cycleCount, 1);
    expect(t4.lastCycle!.returnedAt, secondBack);
    expect(t4.lastCycle!.returnId, r2.id);

    // One log line per operation: reception, customer, 2 shipments, 2 returns, 2 checks, 1 resend.
    expect((await db.collection(Col.logs).get()).size, 9);
  });
}
