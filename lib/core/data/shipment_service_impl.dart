import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'soficlef_common.dart';
import 'ticket_transitions.dart';

/// Registers a "Bon de réception réparation" in one transaction: the
/// `shipments/{bonNumber}` document, every ticket moved to `at_soficlef` with a
/// new cycle, the reception counters, the agent directory, the optional scan
/// and one `shipment.create` log line.
///
/// The scan is a single JPEG of at most 300 KiB, so it is always written inside
/// the transaction (the reception service's "inline" case).
///
/// Every check happens after the reads and before the first write, so a
/// refused shipment writes nothing.
class FirestoreShipmentService implements ShipmentService {
  FirestoreShipmentService(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  @override
  Future<Shipment> create({
    required Actor by,
    required String bonNumber,
    required DateTime date,
    required SoficlefAgent agent,
    required List<String> ticketIds,
    Uint8List? scan,
  }) async {
    // ---- validation -------------------------------------------------------
    final bon = bonNumber.trim();
    if (bon.isEmpty || !isValidDocId(bon)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'bonNumber');
    final ids = [for (final id in ticketIds) id.trim()];
    if (ids.isEmpty || ids.any((id) => id.isEmpty)) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'ticketIds');
    }
    if (ids.toSet().length != ids.length) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'duplicate ticket');
    final cleanedAgent = cleanAgent(agent);
    checkScan(scan);
    // tickets + shipment + log + agent + photo; receptions are added after the reads.
    final fixedWrites = ids.length + 3 + (scan == null ? 0 : 1);
    if (fixedWrites > maxWritesPerTransaction) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
    }

    final shipmentRef = _db.collection(Col.shipments).doc(bon);
    final photoRef = scan == null ? null : _db.collection(Col.photos).doc();
    final now = _clock();

    return _db.runTransaction<Shipment>((tx) async {
      // ---- reads ------------------------------------------------------------
      final existing = await tx.get(shipmentRef);
      if (existing.exists) throw WorkflowError(WorkflowErrorCode.duplicateBon, bon);
      final tickets = await readTickets(tx, _db, ids);
      final agentTx = await AgentTx.read(tx, _db, cleanedAgent);

      // ---- checks (before any write) ----------------------------------------
      const expected = {TicketStatus.received, TicketStatus.toResend};
      for (final t in tickets) {
        if (!expected.contains(t.ticket.status)) throw const WorkflowError.stale();
      }
      final receptions = {for (final t in tickets) t.ticket.receptionId}..remove('');
      if (fixedWrites + receptions.length > maxWritesPerTransaction) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
      }

      // Lines grouped by reference, in first-seen order.
      final byRef = <String, List<String>>{};
      for (final t in tickets) {
        byRef.putIfAbsent(t.ticket.productRef, () => []).add(t.id);
      }
      final lines = [for (final e in byRef.entries) ShipmentLine(ref: e.key, ticketIds: e.value)];
      final sentAt = Timestamp.fromDate(date);

      // ---- writes -------------------------------------------------------------
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      for (final t in tickets) {
        final cycles = t.cyclesCopy();
        final prevN = cycles.isEmpty ? 0 : ((cycles.last['n'] as num?)?.toInt() ?? cycles.length);
        cycles.add(Cycle(n: prevN + 1, bonNumber: bon, sentAt: date).toMap());
        tr.apply(
          t,
          expected: expected,
          to: TicketStatus.atSoficlef,
          missing: false,
          fields: {
            'cycles': cycles,
            'cycleCount': cycles.length,
            'currentBon': bon,
            'shopCheck': null,
            'notifiedAt': null,
            'notifiedVia': null,
          },
        );
      }
      tr.commit();

      agentTx.write(tx, by);
      if (photoRef != null) {
        tx.set(photoRef, scanPhotoData(scan!, kind: 'bon', by: by, extra: {'bonNumber': bon}));
      }

      tx.set(shipmentRef, {
        'bonNumber': bon,
        'date': sentAt,
        'agent': agentTx.agent.toMap(),
        'lines': [for (final l in lines) l.toMap()],
        'ticketIds': ids,
        'unitCount': ids.length,
        'returnedCount': 0,
        'status': 'open',
        'scanPhotoId': photoRef?.id,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': by.uid,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by.uid,
        'lastLogId': logRef.id,
      });

      writeLog(
        tx,
        _db,
        ref: logRef,
        by: by,
        action: LogAction.shipmentCreate,
        entity: LogEntity(type: 'shipment', id: bon, label: bon),
        ticketIds: ids,
        data: {'bonNumber': bon, 'units': ids.length, 'agent': agentTx.agent.fullName},
      );

      return Shipment(
        bonNumber: bon,
        date: date,
        agent: agentTx.agent,
        lines: lines,
        ticketIds: ids,
        returnedCount: 0,
        closed: false,
        scanPhotoId: photoRef?.id,
        createdAt: now,
        createdBy: by.uid,
      );
    });
  }
}
