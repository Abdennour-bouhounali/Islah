/// Write-side contracts. Screens depend on these interfaces only; the
/// implementations live next to this file and are wired in `providers.dart`.
///
/// Rules every implementation must follow:
///  * One user action = one Firestore transaction that writes the change AND
///    its `logs/{id}` line. Either both succeed or neither does.
///  * Every document written in `tickets`, `receptions`, `shipments`, `returns`
///    carries `lastLogId` (id of that log line), `updatedBy` (actor uid) and
///    `updatedAt` (server timestamp). Security rules check them.
///  * The log line uses `at: FieldValue.serverTimestamp()` and `by: actor.toMap()`.
///  * A ticket status only changes through [canTransition]; the transaction
///    re-reads the ticket and throws [WorkflowError.stale] if it moved meanwhile.
///  * Every ticket status change also updates `receptions/{id}.counts`.
library;

import 'dart:typed_data';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket.dart';

/// Firestore collection names.
abstract final class Col {
  static const users = 'users';
  static const customers = 'customers';
  static const customerPhones = 'customerPhones';
  static const receptions = 'receptions';
  static const tickets = 'tickets';
  static const shipments = 'shipments';
  static const returns = 'returns';
  static const soficlefAgents = 'soficlefAgents';
  static const productRefs = 'productRefs';
  static const counters = 'counters';
  static const settings = 'settings';
  static const photos = 'photos';
  static const logs = 'logs';
}

enum WorkflowErrorCode {
  /// The requested status change is not in the transition table.
  invalidTransition,

  /// Someone else changed the ticket first. UI says "status changed, refresh".
  stale,

  /// A shipment with this bon number already exists.
  duplicateBon,

  /// A customer with this phone already exists; [WorkflowError.detail] is its id.
  phoneExists,
  notFound,
  invalidInput,
}

class WorkflowError implements Exception {
  const WorkflowError(this.code, [this.detail]);
  const WorkflowError.stale() : this(WorkflowErrorCode.stale);
  final WorkflowErrorCode code;
  final String? detail;

  @override
  String toString() => 'WorkflowError(${code.name}${detail == null ? '' : ', $detail'})';
}

/// One line typed in the reception form. [photos] are already-compressed WebP images.
class ReceptionLineInput {
  const ReceptionLineInput({required this.ref, required this.qty, this.fault, this.photos = const []});
  final String ref;
  final int qty;
  final String? fault;
  final List<Uint8List> photos;
}

abstract interface class ReceptionService {
  /// Creates the reception `R<yy>-<0000>` and one ticket per unit
  /// (`R26-0052-1` … in line order), all in status `received`.
  /// Pass [customerId] for an existing customer, or [newCustomer] to register
  /// one (throws [WorkflowErrorCode.phoneExists] if the phone is taken).
  /// Also bumps `productRefs/{ref}.count` and the customer's `receptionCount`.
  Future<Reception> create({
    required Actor by,
    String? customerId,
    CustomerInput? newCustomer,
    required List<ReceptionLineInput> lines,
  });
}

abstract interface class TicketWorkflow {
  /// Shop test of a device that came back REPAR (status `ready`).
  /// ok: sets `shopCheck = 'ok'` on the ticket and the last cycle, status unchanged.
  /// not ok: last cycle `shopCheck = 'ko'` + [note], status -> `to_resend`.
  Future<void> check({required Actor by, required String ticketId, required bool ok, String? note});

  /// `not_repaired` or `hg` -> `to_resend` (customer agreed to send it again).
  Future<void> resend({required Actor by, required String ticketId, String? reason});

  /// `received` -> `cancelled` (customer took it back before it left). Never deletes.
  Future<void> cancel({required Actor by, required String ticketId, required String reason});
}

abstract interface class ShipmentService {
  /// Registers a bon: every ticket goes `received`/`to_resend` -> `at_soficlef`,
  /// gets a new [Cycle] (n = previous + 1), `currentBon`, `missing = false`,
  /// `shopCheck = null`. The document id is [bonNumber]; a second create with
  /// the same number throws [WorkflowErrorCode.duplicateBon].
  /// An [agent] with an empty id is saved as a new `soficlefAgents` document.
  Future<Shipment> create({
    required Actor by,
    required String bonNumber,
    required DateTime date,
    required SoficlefAgent agent,
    required List<String> ticketIds,
    Uint8List? scan,
  });
}

abstract interface class ReturnService {
  /// Registers a return document. For each unit, on the ticket's last cycle:
  /// verdict, intervention, returnId, returnDocNumber.
  ///  * verdict != NO LIVRE: status -> verdict.resultStatus, `missing = false`,
  ///    cycle.returnedAt = [date], shipment.returnedCount + 1 (bon closes when all are back).
  ///  * NO LIVRE: status stays `at_soficlef`, `missing = true`.
  /// A unit whose ticket is not `at_soficlef` throws [WorkflowErrorCode.stale].
  /// Each of [scans] (photos of the paper documents) becomes a `photos/{id}` document.
  Future<ReturnDoc> create({
    required Actor by,
    required String docNumber,
    required DateTime date,
    required SoficlefAgent agent,
    required List<String> bonNumbers,
    required List<ReturnUnit> units,
    List<UnmatchedLine> unmatched = const [],
    List<Uint8List> scans = const [],
  });
}

/// Photos live in Firestore (`photos/{id}`, field `bytes` as a Blob) because the
/// project is on the free plan without Cloud Storage. One photo per document,
/// WebP, longest side <= 1024 px, <= 100 KB.
abstract interface class PhotoStore {
  /// Compresses a picked image file to the limits above.
  Future<Uint8List> compress(String filePath);
  Future<Uint8List?> load(String photoId);
}

/// Admin-only account management. Accounts are never deleted: `softDelete`
/// sets `deleted = true, active = false` and the name stays in the logs.
abstract interface class UserAdmin {
  Future<AppUser> create({
    required Actor by,
    required String displayName,
    required String username,
    required String phone,
    required UserRole role,
    required String password,
  });
  Future<void> update({required Actor by, required String uid, String? displayName, String? phone, UserRole? role});
  Future<void> setActive({required Actor by, required String uid, required bool active});
  Future<void> softDelete({required Actor by, required String uid});
}
