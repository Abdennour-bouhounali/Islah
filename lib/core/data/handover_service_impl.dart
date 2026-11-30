import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'handover_contracts.dart';
import 'log_writer.dart';
import 'offline_write.dart';
import 'ticket_transitions.dart';

/// Notify, deliver, reopen. One write (transaction online, queued batch
/// offline) per action, with its log line.
class FirestoreHandoverService implements HandoverService {
  FirestoreHandoverService(this._db, {WriteRunner? runner}) : _runner = runner ?? WriteRunner(_db);

  final FirebaseFirestore _db;
  final WriteRunner _runner;

  /// A log line lists its tickets and a batch is limited to 500 writes; one
  /// customer's order is far below this.
  static const int maxTicketsPerAction = 200;

  static final Set<TicketStatus> _handover = {
    for (final s in TicketStatus.values)
      if (s.isHandover) s,
  };

  @override
  Future<void> notify({required Actor by, required List<String> ticketIds, required NotifyVia via}) {
    final ids = _ids(ticketIds);
    return _runner.run((tx) async {
      final tickets = await readTickets(tx, _db, ids);
      _requireHandover(tickets);
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      for (final t in tickets) {
        tr.apply(
          t,
          expected: _handover,
          fields: {'notifiedAt': FieldValue.serverTimestamp(), 'notifiedVia': via.wire},
        );
      }
      tr.commit();
      writeLog(tx, _db,
          ref: logRef,
          by: by,
          action: LogAction.ticketNotify,
          entity: _entity(tickets),
          ticketIds: ids,
          data: {'via': via.wire, 'units': ids.length});
    });
  }

  @override
  Future<void> deliver({
    required Actor by,
    required List<String> ticketIds,
    required DeliveryMode mode,
    required String to,
    String? note,
  }) {
    final ids = _ids(ticketIds);
    final cleanTo = to.trim();
    if (cleanTo.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'to');
    final cleanNote = _clean(note);
    return _runner.run((tx) async {
      final tickets = await readTickets(tx, _db, ids);
      _requireHandover(tickets);
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      final outcomes = <String, String>{};
      for (final t in tickets) {
        outcomes[t.id] = t.ticket.status.wire;
        tr.apply(
          t,
          expected: _handover,
          to: TicketStatus.delivered,
          fields: {
            'outcome': t.ticket.status.wire,
            'delivery': {
              'at': FieldValue.serverTimestamp(),
              'mode': mode.wire,
              'to': cleanTo,
              'note': cleanNote,
              'by': by.toMap(),
            },
          },
        );
      }
      tr.commit();
      writeLog(tx, _db,
          ref: logRef,
          by: by,
          action: LogAction.ticketDeliver,
          entity: _entity(tickets),
          ticketIds: ids,
          data: {'to': cleanTo, 'mode': mode.wire, 'note': cleanNote, 'units': ids.length, 'outcomes': outcomes},
          changes: {
            'status': [null, TicketStatus.delivered.wire],
          });
    });
  }

  @override
  Future<void> reopen({required Actor by, required String ticketId, required String reason}) {
    final cleanReason = _clean(reason);
    if (cleanReason == null) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'reason');
    return _runner.run((tx) async {
      final t = (await readTickets(tx, _db, [ticketId])).single;
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      final changes = tr.apply(
        t,
        expected: {TicketStatus.delivered},
        to: TicketStatus.toResend,
        // A new round starts: the device is neither tested nor announced.
        fields: {'shopCheck': null, 'notifiedAt': null, 'notifiedVia': null},
      );
      tr.commit();
      writeLog(tx, _db,
          ref: logRef,
          by: by,
          action: LogAction.ticketReopen,
          entity: _entity([t]),
          ticketIds: [t.id],
          data: {'reason': cleanReason},
          changes: changes);
    });
  }

  /// Checked for the whole lot before the first write: one device that moved
  /// meanwhile refuses the action for all of them.
  static void _requireHandover(List<TxTicket> tickets) {
    if (tickets.any((t) => !_handover.contains(t.ticket.status))) throw const WorkflowError.stale();
  }

  /// Distinct ids, in the order given.
  static List<String> _ids(List<String> ticketIds) {
    final ids = ticketIds.toSet().toList();
    if (ids.isEmpty || ids.length > maxTicketsPerAction) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'ticketIds');
    }
    return ids;
  }

  /// Label of the log line (`idsLabel` in the prototype): the ticket numbers
  /// for one or two devices, "R26-0052 (×5)" for more of one order.
  static LogEntity _entity(List<TxTicket> tickets) {
    final first = tickets.first;
    if (tickets.length <= 2) {
      final label = tickets.map((t) => t.ticket.number).join(', ');
      return LogEntity(type: 'ticket', id: first.id, label: label);
    }
    final sameReception = tickets.every((t) => t.ticket.receptionId == first.ticket.receptionId);
    final head = sameReception ? first.ticket.receptionNumber : first.ticket.number;
    return LogEntity(
      type: sameReception ? 'reception' : 'ticket',
      id: sameReception ? first.ticket.receptionId : first.id,
      label: '$head (×${tickets.length})',
    );
  }

  static String? _clean(String? s) {
    final v = s?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }
}
