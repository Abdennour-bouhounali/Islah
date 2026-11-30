import 'people.dart';
import 'ticket_status.dart';

/// One line of a bon: a reference and the tickets that left with it.
class ShipmentLine {
  const ShipmentLine({required this.ref, required this.ticketIds});
  final String ref;
  final List<String> ticketIds;
  int get qty => ticketIds.length;

  factory ShipmentLine.fromMap(Map<String, dynamic> m) => ShipmentLine(
        ref: m['ref'] as String? ?? '',
        ticketIds: List<String>.from(m['ticketIds'] as List? ?? const []),
      );
  Map<String, dynamic> toMap() => {'ref': ref, 'qty': qty, 'ticketIds': ticketIds};
}

/// `shipments/{bonNumber}`: the "Bon de réception réparation".
/// The printed bon number is the document id, so it cannot be entered twice.
class Shipment {
  const Shipment({
    required this.bonNumber,
    required this.date,
    required this.agent,
    required this.lines,
    required this.ticketIds,
    required this.returnedCount,
    required this.closed,
    this.scanPhotoId,
    required this.createdAt,
    required this.createdBy,
  });

  final String bonNumber;
  final DateTime date;
  final SoficlefAgent agent;
  final List<ShipmentLine> lines;
  final List<String> ticketIds;
  final int returnedCount; // units that physically came back
  final bool closed; // status == 'closed' when returnedCount == unitCount
  final String? scanPhotoId;
  final DateTime createdAt;
  final String createdBy;

  int get unitCount => ticketIds.length;

  factory Shipment.fromMap(String id, Map<String, dynamic> m) => Shipment(
        bonNumber: id,
        date: tsToDate(m['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        agent: SoficlefAgent.fromMap(Map<String, dynamic>.from(m['agent'] as Map? ?? const {})),
        lines: [
          for (final l in (m['lines'] as List? ?? const [])) ShipmentLine.fromMap(Map<String, dynamic>.from(l as Map)),
        ],
        ticketIds: List<String>.from(m['ticketIds'] as List? ?? const []),
        returnedCount: (m['returnedCount'] as num?)?.toInt() ?? 0,
        closed: m['status'] == 'closed',
        scanPhotoId: m['scanPhotoId'] as String?,
        createdAt: tsToDate(m['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        createdBy: m['createdBy'] as String? ?? '',
      );
}

/// What SOFICLEF decided for one device, as typed in the return wizard.
class ReturnUnit {
  const ReturnUnit({
    required this.ticketId,
    required this.bonNumber,
    required this.ref,
    required this.verdict,
    this.intervention,
  });
  final String ticketId;
  final String bonNumber;
  final String ref;
  final Verdict verdict;
  final String? intervention;

  factory ReturnUnit.fromMap(Map<String, dynamic> m) => ReturnUnit(
        ticketId: m['ticketId'] as String? ?? '',
        bonNumber: m['bonNumber'] as String? ?? '',
        ref: m['ref'] as String? ?? '',
        verdict: Verdict.fromWire(m['verdict'] as String),
        intervention: m['intervention'] as String?,
      );
  Map<String, dynamic> toMap() => {
        'ticketId': ticketId,
        'bonNumber': bonNumber,
        'ref': ref,
        'verdict': verdict.wire,
        'intervention': intervention,
      };
}

/// A line written on the paper that matches no ticket.
class UnmatchedLine {
  const UnmatchedLine({required this.ref, required this.qty, this.verdict, this.note});
  final String ref;
  final int qty;
  final Verdict? verdict;
  final String? note;

  factory UnmatchedLine.fromMap(Map<String, dynamic> m) => UnmatchedLine(
        ref: m['ref'] as String? ?? '',
        qty: (m['qty'] as num?)?.toInt() ?? 1,
        verdict: m['verdict'] == null ? null : Verdict.fromWire(m['verdict'] as String),
        note: m['note'] as String?,
      );
  Map<String, dynamic> toMap() => {'ref': ref, 'qty': qty, 'verdict': verdict?.wire, 'note': note};
}

/// `returns/{id}`: the return document that comes back with the devices.
class ReturnDoc {
  const ReturnDoc({
    required this.id,
    required this.docNumber,
    required this.date,
    required this.agent,
    required this.bonNumbers,
    required this.units,
    this.unmatched = const [],
    this.scanPhotoIds = const [],
    required this.createdAt,
    required this.createdBy,
  });

  final String id;
  final String docNumber;
  final DateTime date;
  final SoficlefAgent agent;
  final List<String> bonNumbers;
  final List<ReturnUnit> units;
  final List<UnmatchedLine> unmatched;

  /// Photos of the paper documents, in the order they were taken.
  final List<String> scanPhotoIds;

  /// The first scan (older documents stored only this one).
  String? get scanPhotoId => scanPhotoIds.isEmpty ? null : scanPhotoIds.first;
  final DateTime createdAt;
  final String createdBy;

  factory ReturnDoc.fromMap(String id, Map<String, dynamic> m) => ReturnDoc(
        id: id,
        docNumber: m['docNumber'] as String? ?? '',
        date: tsToDate(m['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        agent: SoficlefAgent.fromMap(Map<String, dynamic>.from(m['agent'] as Map? ?? const {})),
        bonNumbers: List<String>.from(m['bonNumbers'] as List? ?? const []),
        units: [
          for (final u in (m['units'] as List? ?? const [])) ReturnUnit.fromMap(Map<String, dynamic>.from(u as Map)),
        ],
        unmatched: [
          for (final u in (m['unmatched'] as List? ?? const []))
            UnmatchedLine.fromMap(Map<String, dynamic>.from(u as Map)),
        ],
        scanPhotoIds: m['scanPhotoIds'] is List
            ? List<String>.from(m['scanPhotoIds'] as List)
            : [if (m['scanPhotoId'] is String) m['scanPhotoId'] as String],
        createdAt: tsToDate(m['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        createdBy: m['createdBy'] as String? ?? '',
      );
}

/// `logs/{id}`: append-only. Written in the same transaction as the change it describes.
class LogEntry {
  const LogEntry({
    required this.id,
    required this.at,
    required this.by,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.entityLabel,
    required this.ticketIds,
    this.data = const {},
    this.changes = const {},
  });

  final String id;
  final DateTime? at; // server time; null only while the write is pending
  final Actor by;
  final String action; // see LogAction
  final String entityType;
  final String entityId;
  final String entityLabel;
  final List<String> ticketIds;
  final Map<String, dynamic> data;
  final Map<String, dynamic> changes; // field -> [before, after]

  factory LogEntry.fromMap(String id, Map<String, dynamic> m) {
    final entity = Map<String, dynamic>.from(m['entity'] as Map? ?? const {});
    return LogEntry(
      id: id,
      at: tsToDate(m['at']),
      by: Actor.fromMap(Map<String, dynamic>.from(m['by'] as Map? ?? const {})),
      action: m['action'] as String? ?? '',
      entityType: entity['type'] as String? ?? '',
      entityId: entity['id'] as String? ?? '',
      entityLabel: entity['label'] as String? ?? '',
      ticketIds: List<String>.from(m['ticketIds'] as List? ?? const []),
      data: Map<String, dynamic>.from(m['data'] as Map? ?? const {}),
      changes: Map<String, dynamic>.from(m['changes'] as Map? ?? const {}),
    );
  }
}

/// Values of `logs.action`.
abstract final class LogAction {
  static const receptionCreate = 'reception.create';
  static const customerCreate = 'customer.create';
  static const ticketUpdate = 'ticket.update';
  static const ticketCancel = 'ticket.cancel';
  static const shipmentCreate = 'shipment.create';
  static const returnCreate = 'return.create';
  static const ticketCheck = 'ticket.check';
  static const ticketResend = 'ticket.resend';
  static const ticketNotify = 'ticket.notify';
  static const ticketDeliver = 'ticket.deliver';
  static const ticketReopen = 'ticket.reopen';
  static const userCreate = 'user.create';
  static const userUpdate = 'user.update';
  static const userDisable = 'user.disable';
  static const userEnable = 'user.enable';
  static const userDelete = 'user.delete';
  static const authLogin = 'auth.login';
}
