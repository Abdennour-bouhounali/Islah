/// The single place that changes a ticket's status (and `missing` flag) inside
/// a Firestore transaction, keeping `receptions/{id}.counts` in sync.
///
/// Firestore transactions need every read before the first write, so use it in
/// two phases:
///
/// ```dart
/// await db.runTransaction((tx) async {
///   // 1. reads
///   final tickets = await readTickets(tx, db, ticketIds);
///   // 2. writes
///   final logId = writeLog(tx, db, by: by, action: ..., entity: ..., ticketIds: ticketIds);
///   final tr = TicketTransitions(tx, db, by: by, logId: logId);
///   for (final t in tickets) {
///     tr.apply(t, expected: {TicketStatus.received}, to: TicketStatus.atSoficlef, fields: {...});
///   }
///   tr.commit(); // writes the reception counters
/// });
/// ```
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/ticket.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';

/// Key of `receptions/{id}.counts` that counts tickets with `missing == true`.
const String missingCountKey = 'missing';

/// A ticket read inside the current transaction.
class TxTicket {
  TxTicket._(this.ref, this.data) : ticket = Ticket.fromMap(ref.id, data);

  final DocumentReference<Map<String, dynamic>> ref;

  /// Raw document data, e.g. to edit `cycles` without losing unknown fields.
  final Map<String, dynamic> data;

  /// Parsed view of [data].
  final Ticket ticket;

  String get id => ref.id;

  /// Raw `cycles` list, deep-copied so it can be edited and written back.
  List<Map<String, dynamic>> cyclesCopy() => [
        for (final c in (data['cycles'] as List? ?? const [])) Map<String, dynamic>.from(c as Map),
      ];
}

/// Reads [ids] in [tx] (all in parallel). Throws `WorkflowError(notFound, id)`
/// if one does not exist. Order of the result follows [ids]; duplicates are read once.
Future<List<TxTicket>> readTickets(Transaction tx, FirebaseFirestore db, Iterable<String> ids) async {
  final unique = ids.toSet().toList();
  final col = db.collection(Col.tickets);
  final snaps = await Future.wait([for (final id in unique) tx.get(col.doc(id))]);
  return [
    for (final s in snaps)
      if (!s.exists || s.data() == null)
        throw WorkflowError(WorkflowErrorCode.notFound, s.id)
      else
        TxTicket._(s.reference, s.data()!),
  ];
}

/// Applies ticket changes in one transaction and aggregates the matching
/// `receptions/{id}.counts` increments, written once per reception by [commit].
///
/// Create it only after every read of the transaction is done.
class TicketTransitions {
  TicketTransitions(this._tx, this._db, {required this.by, required this.logId});

  final Transaction _tx;
  final FirebaseFirestore _db;
  final Actor by;

  /// Id of the log line written in the same transaction (stored as `lastLogId`).
  final String logId;

  final Map<String, Map<String, int>> _deltas = {};
  final Set<String> _done = {};
  bool _committed = false;

  /// Changes one ticket.
  ///
  ///  * [expected]: statuses the operation starts from. If the ticket is in
  ///    another status (someone moved it since the screen was drawn) this
  ///    throws [WorkflowError.stale].
  ///  * [to]: new status, or null to keep the status (e.g. shop check ok,
  ///    NO LIVRE). If not allowed by [canTransition] this throws
  ///    `WorkflowError(invalidTransition)`.
  ///  * [missing]: new `missing` flag, or null to keep it. `missing` only has a
  ///    meaning on `at_soficlef`, so it is cleared automatically when the
  ///    ticket leaves that status.
  ///  * [fields]: any other ticket fields to write (cycles, currentBon, ...).
  ///    They must not contain status/missing/updatedAt/updatedBy/lastLogId.
  ///
  /// Always writes `updatedAt`, `updatedBy`, `lastLogId` on the ticket.
  /// Returns the `changes` map for the log line (`{status: [before, after]}`,
  /// `{missing: [before, after]}`, or empty).
  Map<String, List<Object?>> apply(
    TxTicket t, {
    required Set<TicketStatus> expected,
    TicketStatus? to,
    bool? missing,
    Map<String, Object?> fields = const {},
  }) {
    if (_committed) throw StateError('TicketTransitions already committed');
    if (!_done.add(t.id)) throw StateError('Ticket ${t.id} changed twice in one transaction');
    assert(
      !fields.keys.any(const {'status', 'missing', 'updatedAt', 'updatedBy', 'lastLogId'}.contains),
      'reserved field passed in `fields`',
    );

    final from = t.ticket.status;
    if (!expected.contains(from)) throw const WorkflowError.stale();
    final newStatus = to ?? from;
    if (to != null && !canTransition(from, to)) {
      throw WorkflowError(WorkflowErrorCode.invalidTransition, '${from.wire}->${to.wire}');
    }

    final oldMissing = t.ticket.missing;
    final newMissing = newStatus == TicketStatus.atSoficlef ? (missing ?? oldMissing) : false;

    final update = <String, Object?>{
      ...fields,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': by.uid,
      'lastLogId': logId,
    };
    final changes = <String, List<Object?>>{};
    final delta = _deltas.putIfAbsent(t.ticket.receptionId, () => {});

    if (newStatus != from) {
      update['status'] = newStatus.wire;
      changes['status'] = [from.wire, newStatus.wire];
      delta[from.wire] = (delta[from.wire] ?? 0) - 1;
      delta[newStatus.wire] = (delta[newStatus.wire] ?? 0) + 1;
    }
    if (newMissing != oldMissing) {
      update['missing'] = newMissing;
      changes['missing'] = [oldMissing, newMissing];
      delta[missingCountKey] = (delta[missingCountKey] ?? 0) + (newMissing ? 1 : -1);
    }

    _tx.update(t.ref, update);
    return changes;
  }

  /// Writes one update per touched reception: counts increments plus
  /// `updatedAt`, `updatedBy`, `lastLogId`. Call once, after the last [apply].
  void commit() {
    if (_committed) throw StateError('TicketTransitions already committed');
    _committed = true;
    final col = _db.collection(Col.receptions);
    for (final e in _deltas.entries) {
      if (e.key.isEmpty) continue; // ticket without reception: nothing to keep in sync
      _tx.update(col.doc(e.key), {
        for (final d in e.value.entries)
          if (d.value != 0) 'counts.${d.key}': FieldValue.increment(d.value),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by.uid,
        'lastLogId': logId,
      });
    }
  }
}
