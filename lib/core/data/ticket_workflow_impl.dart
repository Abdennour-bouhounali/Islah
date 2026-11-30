import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'offline_write.dart';
import 'ticket_transitions.dart';

/// Single-ticket actions: shop check, resend, cancel. One write each
/// (transaction online, queued batch offline), with its log line.
class FirestoreTicketWorkflow implements TicketWorkflow {
  FirestoreTicketWorkflow(this._db, {WriteRunner? runner}) : _runner = runner ?? WriteRunner(_db);

  final FirebaseFirestore _db;
  final WriteRunner _runner;

  static LogEntity _entity(TxTicket t) => LogEntity(type: 'ticket', id: t.id, label: t.ticket.number);

  @override
  Future<void> check({required Actor by, required String ticketId, required bool ok, String? note}) {
    final cleanNote = _clean(note);
    return _runner.run((tx) async {
      final t = (await readTickets(tx, _db, [ticketId])).single;
      if (t.ticket.status != TicketStatus.ready) throw const WorkflowError.stale();
      final cycles = t.cyclesCopy();
      if (cycles.isEmpty) throw WorkflowError(WorkflowErrorCode.invalidInput, 'no cycle');
      final last = cycles.last;
      last['shopCheck'] = ok ? 'ok' : 'ko';
      if (!ok) last['shopCheckNote'] = cleanNote;
      final to = ok ? null : TicketStatus.toResend;

      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      final changes = tr.apply(
        t,
        expected: {TicketStatus.ready},
        to: to,
        fields: {'cycles': cycles, 'shopCheck': ok ? 'ok' : null},
      );
      tr.commit();
      writeLog(tx, _db,
          ref: logRef,
          by: by,
          action: LogAction.ticketCheck,
          entity: _entity(t),
          ticketIds: [t.id],
          data: {'ok': ok, 'note': cleanNote},
          changes: changes);
    });
  }

  @override
  Future<void> resend({required Actor by, required String ticketId, String? reason}) {
    final cleanReason = _clean(reason);
    return _runner.run((tx) async {
      final t = (await readTickets(tx, _db, [ticketId])).single;
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      final changes = tr.apply(
        t,
        expected: {TicketStatus.notRepaired, TicketStatus.hg},
        to: TicketStatus.toResend,
        // What the customer was told is about the round that just ended.
        fields: {'notifiedAt': null, 'notifiedVia': null},
      );
      tr.commit();
      writeLog(tx, _db,
          ref: logRef,
          by: by,
          action: LogAction.ticketResend,
          entity: _entity(t),
          ticketIds: [t.id],
          data: {'reason': cleanReason},
          changes: changes);
    });
  }

  @override
  Future<void> cancel({required Actor by, required String ticketId, required String reason}) async {
    final cleanReason = _clean(reason);
    if (cleanReason == null) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'reason');
    return _runner.run((tx) async {
      final t = (await readTickets(tx, _db, [ticketId])).single;
      final logRef = newLogRef(_db);
      final tr = TicketTransitions(tx, _db, by: by, logId: logRef.id);
      final changes = tr.apply(
        t,
        expected: {TicketStatus.received},
        to: TicketStatus.cancelled,
        fields: {'cancelReason': cleanReason},
      );
      tr.commit();
      writeLog(tx, _db,
          ref: logRef,
          by: by,
          action: LogAction.ticketCancel,
          entity: _entity(t),
          ticketIds: [t.id],
          data: {'reason': cleanReason},
          changes: changes);
    });
  }

  static String? _clean(String? s) {
    final v = s?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }
}
