import 'people.dart';
import 'ticket_status.dart';

/// One trip to SOFICLEF and back. Stored in `tickets.cycles[]`; never removed.
class Cycle {
  const Cycle({
    required this.n,
    required this.bonNumber,
    required this.sentAt,
    this.returnId,
    this.returnDocNumber,
    this.returnedAt,
    this.verdict,
    this.intervention,
    this.repairDate,
    this.shopCheck,
    this.shopCheckNote,
  });

  final int n; // 1-based
  final String bonNumber;
  final DateTime sentAt;
  final String? returnId;
  final String? returnDocNumber;
  final DateTime? returnedAt; // null while at SOFICLEF, and for NO LIVRE
  final Verdict? verdict;
  final String? intervention;
  final DateTime? repairDate;
  final String? shopCheck; // 'ok' | 'ko'
  final String? shopCheckNote;

  factory Cycle.fromMap(Map<String, dynamic> m) => Cycle(
        n: (m['n'] as num?)?.toInt() ?? 1,
        bonNumber: m['bonNumber'] as String? ?? '',
        sentAt: tsToDate(m['sentAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        returnId: m['returnId'] as String?,
        returnDocNumber: m['returnDocNumber'] as String?,
        returnedAt: tsToDate(m['returnedAt']),
        verdict: m['verdict'] == null ? null : Verdict.fromWire(m['verdict'] as String),
        intervention: m['intervention'] as String?,
        repairDate: tsToDate(m['repairDate']),
        shopCheck: m['shopCheck'] as String?,
        shopCheckNote: m['shopCheckNote'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'n': n,
        'bonNumber': bonNumber,
        'sentAt': dateToTs(sentAt),
        'returnId': returnId,
        'returnDocNumber': returnDocNumber,
        'returnedAt': dateToTs(returnedAt),
        'verdict': verdict?.wire,
        'intervention': intervention,
        'repairDate': dateToTs(repairDate),
        'shopCheck': shopCheck,
        'shopCheckNote': shopCheckNote,
      };

  Cycle copyWith({
    String? returnId,
    String? returnDocNumber,
    DateTime? returnedAt,
    Verdict? verdict,
    String? intervention,
    DateTime? repairDate,
    String? shopCheck,
    String? shopCheckNote,
  }) =>
      Cycle(
        n: n,
        bonNumber: bonNumber,
        sentAt: sentAt,
        returnId: returnId ?? this.returnId,
        returnDocNumber: returnDocNumber ?? this.returnDocNumber,
        returnedAt: returnedAt ?? this.returnedAt,
        verdict: verdict ?? this.verdict,
        intervention: intervention ?? this.intervention,
        repairDate: repairDate ?? this.repairDate,
        shopCheck: shopCheck ?? this.shopCheck,
        shopCheckNote: shopCheckNote ?? this.shopCheckNote,
      );
}

/// `tickets/{id}`: one device. The unit that is tracked.
class Ticket {
  const Ticket({
    required this.id,
    required this.number,
    required this.receptionId,
    required this.receptionNumber,
    required this.index,
    required this.status,
    required this.missing,
    required this.customer,
    required this.productRef,
    this.fault,
    this.photoIds = const [],
    required this.receivedAt,
    this.cycles = const [],
    this.currentBon,
    this.shopCheck,
    this.notifiedAt,
    this.notifiedVia,
    this.delivery,
    this.outcome,
    this.cancelReason,
    this.updatedAt,
    this.updatedBy,
  });

  final String id;
  final String number; // "R26-0052-3"
  final String receptionId;
  final String receptionNumber; // "R26-0052"
  final int index; // 1-based position inside the reception
  final TicketStatus status;
  final bool missing;
  final CustomerSnap customer;
  final String productRef;
  final String? fault;
  final List<String> photoIds; // ids in `photos/`
  final DateTime receivedAt;
  final List<Cycle> cycles;
  final String? currentBon;
  final String? shopCheck; // 'ok' once tested in the shop during the current cycle
  final DateTime? notifiedAt;
  final String? notifiedVia; // 'whatsapp' | 'phone'
  final Map<String, dynamic>? delivery; // phase 2
  final TicketStatus? outcome; // status at delivery time, phase 2
  final String? cancelReason;
  final DateTime? updatedAt;
  final String? updatedBy;

  DisplayStatus get display => DisplayStatus.of(status, missing: missing);
  Cycle? get lastCycle => cycles.isEmpty ? null : cycles.last;
  int get cycleCount => cycles.length;

  factory Ticket.fromMap(String id, Map<String, dynamic> m) => Ticket(
        id: id,
        number: m['number'] as String? ?? '',
        receptionId: m['receptionId'] as String? ?? '',
        receptionNumber: m['receptionNumber'] as String? ?? '',
        index: (m['index'] as num?)?.toInt() ?? 1,
        status: TicketStatus.fromWire(m['status'] as String? ?? 'received'),
        missing: m['missing'] as bool? ?? false,
        customer: CustomerSnap.fromMap(Map<String, dynamic>.from(m['customer'] as Map? ?? const {})),
        productRef: m['productRef'] as String? ?? '',
        fault: m['fault'] as String?,
        photoIds: List<String>.from(m['photoIds'] as List? ?? const []),
        receivedAt: tsToDate(m['receivedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        cycles: [
          for (final c in (m['cycles'] as List? ?? const [])) Cycle.fromMap(Map<String, dynamic>.from(c as Map)),
        ],
        currentBon: m['currentBon'] as String?,
        shopCheck: m['shopCheck'] as String?,
        notifiedAt: tsToDate(m['notifiedAt']),
        notifiedVia: m['notifiedVia'] as String?,
        delivery: m['delivery'] == null ? null : Map<String, dynamic>.from(m['delivery'] as Map),
        outcome: m['outcome'] == null ? null : TicketStatus.fromWire(m['outcome'] as String),
        cancelReason: m['cancelReason'] as String?,
        updatedAt: tsToDate(m['updatedAt']),
        updatedBy: m['updatedBy'] as String?,
      );
}

/// One line of the reception form: a product reference and how many units.
class ReceptionLine {
  const ReceptionLine({required this.ref, required this.qty, this.fault, this.photoIds = const []});
  final String ref;
  final int qty;
  final String? fault;
  final List<String> photoIds;

  factory ReceptionLine.fromMap(Map<String, dynamic> m) => ReceptionLine(
        ref: m['ref'] as String? ?? '',
        qty: (m['qty'] as num?)?.toInt() ?? 1,
        fault: m['fault'] as String?,
        photoIds: List<String>.from(m['photoIds'] as List? ?? const []),
      );

  Map<String, dynamic> toMap() => {'ref': ref, 'qty': qty, 'fault': fault, 'photoIds': photoIds};
}

/// `receptions/{id}`: one visit of one customer, N lines, one ticket per unit.
class Reception {
  const Reception({
    required this.id,
    required this.number,
    required this.customer,
    required this.lines,
    required this.ticketIds,
    required this.counts,
    required this.createdAt,
    required this.createdBy,
  });

  final String id;
  final String number; // "R26-0052"
  final CustomerSnap customer;
  final List<ReceptionLine> lines;
  final List<String> ticketIds;

  /// Number of tickets per status wire name, plus `missing`. Kept in sync on every transition.
  final Map<String, int> counts;
  final DateTime createdAt;
  final String createdBy;

  int get unitCount => ticketIds.length;

  factory Reception.fromMap(String id, Map<String, dynamic> m) => Reception(
        id: id,
        number: m['number'] as String? ?? '',
        customer: CustomerSnap.fromMap(Map<String, dynamic>.from(m['customer'] as Map? ?? const {})),
        lines: [
          for (final l in (m['lines'] as List? ?? const [])) ReceptionLine.fromMap(Map<String, dynamic>.from(l as Map)),
        ],
        ticketIds: List<String>.from(m['ticketIds'] as List? ?? const []),
        counts: {
          for (final e in (m['counts'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt(),
        },
        createdAt: tsToDate(m['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        createdBy: m['createdBy'] as String? ?? '',
      );
}
