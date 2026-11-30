import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'soficlef_common.dart';
import 'ticket_transitions.dart';

/// Registers a SOFICLEF return document in one transaction: the verdict on
/// each ticket's last cycle, the status changes and reception counters, the
/// shipments' `returnedCount` / `status`, the `returns/{id}` document, the agent
/// directory, the optional scans and one `return.create` log line.
///
/// A unit counts as physically returned when its verdict is not NO LIVRE. Such
/// a ticket leaves `at_soficlef`, so it can never be counted twice. A NO LIVRE
/// unit stays `at_soficlef` with `missing = true` and is counted the day it
/// arrives with a real verdict in a later return.
///
/// Every check happens after the reads and before the first write.
class FirestoreReturnService implements ReturnService {
  FirestoreReturnService(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  @override
  Future<ReturnDoc> create({
    required Actor by,
    required String docNumber,
    required DateTime date,
    required SoficlefAgent agent,
    required List<String> bonNumbers,
    required List<ReturnUnit> units,
    List<UnmatchedLine> unmatched = const [],
    List<Uint8List> scans = const [],
  }) async {
    // ---- validation -------------------------------------------------------
    if (units.isEmpty && unmatched.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'units');
    final cleanUnits = <ReturnUnit>[];
    final seen = <String>{};
    for (final u in units) {
      final id = u.ticketId.trim();
      final bon = u.bonNumber.trim();
      if (id.isEmpty || !isValidDocId(id)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'ticketId');
      if (bon.isEmpty || !isValidDocId(bon)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'bonNumber');
      if (!seen.add(id)) throw WorkflowError(WorkflowErrorCode.invalidInput, 'duplicate ticket $id');
      cleanUnits.add(
        ReturnUnit(
          ticketId: id,
          bonNumber: bon,
          ref: u.ref.trim(),
          verdict: u.verdict,
          intervention: cleanText(u.intervention),
        ),
      );
    }
    final cleanUnmatched = <UnmatchedLine>[];
    for (final l in unmatched) {
      final ref = l.ref.trim();
      if (ref.isEmpty || l.qty < 1) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'unmatched');
      cleanUnmatched.add(UnmatchedLine(ref: ref, qty: l.qty, verdict: l.verdict, note: cleanText(l.note)));
    }
    final cleanedAgent = cleanAgent(agent);
    scans.forEach(checkScan);

    final now = _clock();
    final number = cleanText(docNumber) ?? _generatedNumber(now);

    // Bons of the document: those given, then those of the units, deduplicated, in order.
    final bons = <String>[
      ...{
        for (final b in bonNumbers)
          if (b.trim().isNotEmpty) b.trim(),
        for (final u in cleanUnits) u.bonNumber,
      },
    ];
    final unitBons = {for (final u in cleanUnits) u.bonNumber};
    // tickets + shipments + return + log + agent + photo; receptions are added after the reads.
    final fixedWrites = cleanUnits.length + unitBons.length + 3 + scans.length;
    if (fixedWrites > maxWritesPerTransaction) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
    }

    final returnRef = _db.collection(Col.returns).doc();
    final photoRefs = [for (final _ in scans) _db.collection(Col.photos).doc()];
    final shipmentsCol = _db.collection(Col.shipments);

    return _db.runTransaction<ReturnDoc>((tx) async {
      // ---- reads ------------------------------------------------------------
      final tickets = await readTickets(tx, _db, [for (final u in cleanUnits) u.ticketId]);
      final shipmentSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final b in unitBons) {
        shipmentSnaps[b] = await tx.get(shipmentsCol.doc(b));
      }
      final agentTx = await AgentTx.read(tx, _db, cleanedAgent);

      // ---- checks (before any write) ----------------------------------------
      final returnedPerBon = <String, int>{};
      for (var i = 0; i < cleanUnits.length; i++) {
        final u = cleanUnits[i];
        final t = tickets[i].ticket;
        if (t.status != TicketStatus.atSoficlef) throw const WorkflowError.stale();
        if (t.lastCycle?.bonNumber != u.bonNumber) {
          throw WorkflowError(WorkflowErrorCode.invalidInput, 'bon ${u.bonNumber} for ${t.number}');
        }
        if (u.verdict != Verdict.noLivre) returnedPerBon[u.bonNumber] = (returnedPerBon[u.bonNumber] ?? 0) + 1;
      }
      final shipmentUpdates = <String, (int, bool)>{};
      for (final b in unitBons) {
        final s = shipmentSnaps[b]!;
        if (!s.exists) throw WorkflowError(WorkflowErrorCode.notFound, b);
        final d = s.data()!;
        final unitCount = (d['unitCount'] as num?)?.toInt() ?? (d['ticketIds'] as List? ?? const []).length;
        final returned = ((d['returnedCount'] as num?)?.toInt() ?? 0) + (returnedPerBon[b] ?? 0);
        if (returned > unitCount) throw WorkflowError(WorkflowErrorCode.invalidInput, 'returnedCount $b');
        shipmentUpdates[b] = (returned, returned >= unitCount);
      }
      final receptions = {for (final t in tickets) t.ticket.receptionId}..remove('');
      if (fixedWrites + receptions.length > maxWritesPerTransaction) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
      }

      // ---- writes -------------------------------------------------------------
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      final returnedAt = Timestamp.fromDate(date);
      var received = 0;
      var missing = 0;
      for (var i = 0; i < cleanUnits.length; i++) {
        final u = cleanUnits[i];
        final t = tickets[i];
        final cycles = t.cyclesCopy();
        final last = cycles.last;
        last['verdict'] = u.verdict.wire;
        last['intervention'] = u.intervention;
        last['returnId'] = returnRef.id;
        last['returnDocNumber'] = number;
        final arrived = u.verdict != Verdict.noLivre;
        if (arrived) {
          last['returnedAt'] = returnedAt;
          received++;
        } else {
          missing++;
        }
        tr.apply(
          t,
          expected: {TicketStatus.atSoficlef},
          to: arrived ? u.verdict.resultStatus : null,
          missing: !arrived,
          fields: {'cycles': cycles},
        );
      }
      tr.commit();

      for (final e in shipmentUpdates.entries) {
        final (returned, closed) = e.value;
        tx.update(shipmentsCol.doc(e.key), {
          'returnedCount': returned,
          'status': closed ? 'closed' : 'open',
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': by.uid,
          'lastLogId': logRef.id,
        });
      }

      agentTx.write(tx, by);
      for (var i = 0; i < scans.length; i++) {
        tx.set(
          photoRefs[i],
          scanPhotoData(scans[i], kind: 'return', by: by, extra: {'returnId': returnRef.id, 'docNumber': number}),
        );
      }

      tx.set(returnRef, {
        'docNumber': number,
        'date': Timestamp.fromDate(date),
        'agent': agentTx.agent.toMap(),
        'bonNumbers': bons,
        'units': [for (final u in cleanUnits) u.toMap()],
        'unmatched': [for (final l in cleanUnmatched) l.toMap()],
        'receivedCount': received,
        'missingCount': missing,
        'scanPhotoId': photoRefs.isEmpty ? null : photoRefs.first.id,
        'scanPhotoIds': [for (final r in photoRefs) r.id],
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
        action: LogAction.returnCreate,
        entity: LogEntity(type: 'return', id: returnRef.id, label: number),
        ticketIds: [for (final u in cleanUnits) u.ticketId],
        data: {
          'docNumber': number,
          'received': received,
          'missing': missing,
          'verdicts': {for (final u in cleanUnits) u.ticketId: u.verdict.wire},
        },
      );

      return ReturnDoc(
        id: returnRef.id,
        docNumber: number,
        date: date,
        agent: agentTx.agent,
        bonNumbers: bons,
        units: cleanUnits,
        unmatched: cleanUnmatched,
        scanPhotoIds: [for (final r in photoRefs) r.id],
        createdAt: now,
        createdBy: by.uid,
      );
    });
  }

  /// `RT-<yyMMdd-HHmm>` for a document printed without a number.
  static String _generatedNumber(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'RT-${two(t.year % 100)}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
  }
}
