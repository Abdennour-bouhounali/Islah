/// Admin-only permanent deletion.
///
/// The one exception to "nothing is ever deleted": the admin can remove a
/// device file, an order, a customer, a photo, a product reference, an
/// account, a SOFICLEF agent, a bon or a return document for good. The
/// journal is never deleted: every deletion writes one `admin.delete` line
/// (who, when, what) in the same transaction, and older lines about the item
/// stay. Documents that only lose a reference (an order losing one of its
/// devices, a bon losing a unit) are updated in that same transaction so the
/// counters stay true.
///
/// Deletions are plain transactions: they need a connection.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/ticket.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'ticket_transitions.dart' show missingCountKey;

/// `logs.action` of a permanent deletion. Only admins may write it (rules).
const String adminDeleteAction = 'admin.delete';

/// `data.kind` / `entity.type` of an [adminDeleteAction] line.
abstract final class DeletedKind {
  static const ticket = 'ticket';
  static const reception = 'reception';
  static const customer = 'customer';
  static const photo = 'photo';
  static const productRef = 'productRef';
  static const user = 'user';
  static const agent = 'agent';
  static const shipment = 'shipment';
  static const returnDoc = 'return';
}

/// Why a bon cannot be deleted yet: some of its devices are still at SOFICLEF.
const String bonBusyDetail = 'bon-busy';

abstract interface class AdminDelete {
  /// One device file, its photos (unless another device of the order still
  /// uses them) and its place in its order and bons. The order is deleted too
  /// when it was its last device.
  Future<void> ticket({required Actor by, required String ticketId});

  /// A whole order with all its devices.
  Future<void> reception({required Actor by, required String receptionId});

  /// A customer, their phone index and all their orders and devices.
  Future<void> customer({required Actor by, required String customerId});

  /// One device photo; it is also removed from the devices and order lines that show it.
  Future<void> photo({required Actor by, required String photoId});

  /// A suggestion of the reference field (`productRefs/{docId}`). Devices keep their reference.
  Future<void> productRef({required Actor by, required String docId});

  /// An account document. Never the admin's own. The sign-in stays in
  /// Firebase Auth (no server code on the free plan) but can no longer open the app.
  Future<void> user({required Actor by, required String uid});

  /// A SOFICLEF agent of the picker list. Old bons keep their copy of the name.
  Future<void> agent({required Actor by, required String agentId});

  /// A bon and its scan. Refused with `WorkflowError(invalidInput, bonBusyDetail)`
  /// while some of its devices are still at SOFICLEF under it.
  Future<void> shipment({required Actor by, required String bonNumber});

  /// A return document and its scans. Device statuses do not change.
  Future<void> returnDoc({required Actor by, required String returnId});
}

class FirestoreAdminDelete implements AdminDelete {
  FirestoreAdminDelete(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String name) => _db.collection(name);

  static void _requireAdmin(Actor by) {
    if (by.role != UserRole.admin) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'admin only');
  }

  static Map<String, Object?> _stamp(Actor by, String logId) => {
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by.uid,
        'lastLogId': logId,
      };

  void _log(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref, {
    required Actor by,
    required String kind,
    required String id,
    required String label,
    List<String> ticketIds = const [],
    Map<String, dynamic> data = const {},
  }) {
    writeLog(tx, _db,
        ref: ref,
        by: by,
        action: adminDeleteAction,
        entity: LogEntity(type: kind, id: id, label: label),
        ticketIds: ticketIds,
        data: {'kind': kind, ...data});
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _mustGet(Transaction tx, DocumentReference<Map<String, dynamic>> ref) async {
    final s = await tx.get(ref);
    if (!s.exists || s.data() == null) throw WorkflowError(WorkflowErrorCode.notFound, ref.id);
    return s;
  }

  // ------------------------------------------------------------- devices

  @override
  Future<void> ticket({required Actor by, required String ticketId}) async {
    _requireAdmin(by);
    final snap = await _col(Col.tickets).doc(ticketId).get();
    if (!snap.exists) throw WorkflowError(WorkflowErrorCode.notFound, ticketId);
    final receptionId = snap.data()?['receptionId'] as String? ?? '';
    await _deleteFromReception(by, receptionId: receptionId, only: {ticketId});
  }

  @override
  Future<void> reception({required Actor by, required String receptionId}) {
    _requireAdmin(by);
    return _deleteFromReception(by, receptionId: receptionId, only: null);
  }

  /// Deletes [only] (or every device when null) of one order, in one transaction.
  Future<void> _deleteFromReception(Actor by, {required String receptionId, required Set<String>? only}) {
    return _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      DocumentSnapshot<Map<String, dynamic>>? recSnap;
      List<String> orderIds;
      if (receptionId.isEmpty) {
        orderIds = [...?only];
      } else {
        recSnap = await _mustGet(tx, _col(Col.receptions).doc(receptionId));
        orderIds = List<String>.from(recSnap.data()!['ticketIds'] as List? ?? const []);
      }
      final ticketSnaps = await Future.wait([for (final id in orderIds) tx.get(_col(Col.tickets).doc(id))]);
      final tickets = <String, Ticket>{
        for (final s in ticketSnaps)
          if (s.exists && s.data() != null) s.id: Ticket.fromMap(s.id, s.data()!),
      };
      final doomedIds = only ?? orderIds.toSet();
      for (final id in doomedIds) {
        if (!tickets.containsKey(id)) throw WorkflowError(WorkflowErrorCode.notFound, id);
      }
      final doomed = [for (final id in orderIds) if (doomedIds.contains(id)) tickets[id]!];
      final remaining = [for (final id in orderIds) if (!doomedIds.contains(id) && tickets.containsKey(id)) tickets[id]!];
      final wholeOrder = remaining.isEmpty;

      final bons = {for (final t in doomed) for (final c in t.cycles) c.bonNumber}..remove('');
      final bonSnaps = {
        for (final b in bons) b: await tx.get(_col(Col.shipments).doc(b)),
      };
      final recData = recSnap?.data();
      final customerId = (recData?['customer'] as Map?)?['id'] as String? ?? '';
      DocumentSnapshot<Map<String, dynamic>>? customerSnap;
      if (wholeOrder && customerId.isNotEmpty) customerSnap = await tx.get(_col(Col.customers).doc(customerId));

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);

      // Photos: only those no remaining device of the order shows.
      final keptPhotos = {for (final t in remaining) ...t.photoIds};
      final lines = [
        for (final l in (recData?['lines'] as List? ?? const [])) Map<String, dynamic>.from(l as Map),
      ];
      final doomedPhotos = {
        for (final t in doomed) ...t.photoIds,
        if (wholeOrder)
          for (final l in lines) ...List<String>.from(l['photoIds'] as List? ?? const []),
      }..removeAll(keptPhotos);
      for (final p in doomedPhotos) {
        tx.delete(_col(Col.photos).doc(p));
      }

      // Bons that carried these devices.
      for (final e in bonSnaps.entries) {
        if (!e.value.exists || e.value.data() == null) continue;
        _shrinkShipment(tx, e.value, doomed, stamp);
      }

      // The order.
      if (recSnap != null) {
        if (wholeOrder) {
          tx.delete(recSnap.reference);
          if (customerSnap != null && customerSnap.exists) {
            tx.update(customerSnap.reference, {'receptionCount': FieldValue.increment(-1)});
          }
        } else {
          final counts = <String, int>{};
          for (final t in doomed) {
            counts[t.status.wire] = (counts[t.status.wire] ?? 0) - 1;
            if (t.missing) counts[missingCountKey] = (counts[missingCountKey] ?? 0) - 1;
          }
          for (final t in doomed) {
            // One unit less on the last line of that reference that still has some.
            final i = lines.lastIndexWhere((l) => l['ref'] == t.productRef && ((l['qty'] as num?) ?? 0) > 0);
            if (i >= 0) lines[i]['qty'] = ((lines[i]['qty'] as num).toInt()) - 1;
          }
          for (final l in lines) {
            l['photoIds'] = [
              for (final p in List<String>.from(l['photoIds'] as List? ?? const []))
                if (!doomedPhotos.contains(p)) p,
            ];
          }
          tx.update(recSnap.reference, {
            'ticketIds': [for (final t in remaining) t.id],
            'lines': [for (final l in lines) if (((l['qty'] as num?) ?? 0) > 0) l],
            for (final c in counts.entries) 'counts.${c.key}': FieldValue.increment(c.value),
            ...stamp,
          });
        }
      }

      for (final t in doomed) {
        tx.delete(_col(Col.tickets).doc(t.id));
      }

      final first = doomed.first;
      final isOrder = wholeOrder && recSnap != null;
      _log(tx, logRef,
          by: by,
          kind: isOrder ? DeletedKind.reception : DeletedKind.ticket,
          id: isOrder ? receptionId : first.id,
          label: isOrder ? first.receptionNumber : first.number,
          ticketIds: [for (final t in doomed) t.id],
          data: {
            'units': doomed.length,
            'customer': first.customer.name,
            'refs': [for (final t in doomed) t.productRef],
          });
    });
  }

  /// Takes [doomed] out of one bon: ids, lines, counters. A bon left empty is deleted with its scan.
  void _shrinkShipment(
    Transaction tx,
    DocumentSnapshot<Map<String, dynamic>> snap,
    List<Ticket> doomed,
    Map<String, Object?> stamp,
  ) {
    final d = snap.data()!;
    final bon = snap.id;
    final out = {for (final t in doomed) t.id};
    final ids = [for (final id in List<String>.from(d['ticketIds'] as List? ?? const [])) if (!out.contains(id)) id];
    if (ids.isEmpty) {
      tx.delete(snap.reference);
      final scan = d['scanPhotoId'] as String?;
      if (scan != null) tx.delete(_col(Col.photos).doc(scan));
      return;
    }
    final backGone = doomed.where((t) => t.cycles.any((c) => c.bonNumber == bon && c.returnedAt != null)).length;
    final returned = (((d['returnedCount'] as num?) ?? 0).toInt() - backGone).clamp(0, ids.length);
    final lines = <Map<String, dynamic>>[];
    for (final l in (d['lines'] as List? ?? const [])) {
      final m = Map<String, dynamic>.from(l as Map);
      final lineIds = [for (final id in List<String>.from(m['ticketIds'] as List? ?? const [])) if (!out.contains(id)) id];
      if (lineIds.isEmpty) continue;
      lines.add({...m, 'ticketIds': lineIds, 'qty': lineIds.length});
    }
    tx.update(snap.reference, {
      'ticketIds': ids,
      'lines': lines,
      'unitCount': ids.length,
      'returnedCount': returned,
      'status': returned == ids.length ? 'closed' : 'open',
      ...stamp,
    });
  }

  @override
  Future<void> customer({required Actor by, required String customerId}) async {
    _requireAdmin(by);
    // Orders first, one transaction each (an order can be big); the customer last.
    final orders = await _col(Col.receptions).where('customer.id', isEqualTo: customerId).get();
    for (final o in orders.docs) {
      await _deleteFromReception(by, receptionId: o.id, only: null);
    }
    await _db.runTransaction((tx) async {
      final c = await _mustGet(tx, _col(Col.customers).doc(customerId));
      final data = c.data()!;
      final phone = data['phone'] as String? ?? '';
      DocumentSnapshot<Map<String, dynamic>>? link;
      if (phone.isNotEmpty) link = await tx.get(_col(Col.customerPhones).doc(phone));
      final logRef = newLogRef(_db);
      tx.delete(c.reference);
      if (link != null && link.exists && link.data()?['customerId'] == customerId) tx.delete(link.reference);
      _log(tx, logRef,
          by: by,
          kind: DeletedKind.customer,
          id: customerId,
          label: data['name'] as String? ?? '',
          data: {'phone': phone, 'orders': orders.docs.length});
    });
  }

  // --------------------------------------------------------------- photos

  @override
  Future<void> photo({required Actor by, required String photoId}) async {
    _requireAdmin(by);
    final users = await _col(Col.tickets).where('photoIds', arrayContains: photoId).get();
    await _db.runTransaction((tx) async {
      final photo = await _mustGet(tx, _col(Col.photos).doc(photoId));
      final ticketSnaps = await Future.wait([for (final d in users.docs) tx.get(d.reference)]);
      final tickets = [
        for (final s in ticketSnaps)
          if (s.exists && s.data() != null) Ticket.fromMap(s.id, s.data()!),
      ];
      final recIds = {for (final t in tickets) t.receptionId}..remove('');
      final recSnaps = [for (final id in recIds) await tx.get(_col(Col.receptions).doc(id))];

      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      for (final t in tickets) {
        tx.update(_col(Col.tickets).doc(t.id), {
          'photoIds': FieldValue.arrayRemove([photoId]),
          ...stamp,
        });
      }
      for (final r in recSnaps) {
        if (!r.exists || r.data() == null) continue;
        final lines = [
          for (final l in (r.data()!['lines'] as List? ?? const []))
            {
              ...Map<String, dynamic>.from(l as Map),
              'photoIds': [
                for (final p in List<String>.from(l['photoIds'] as List? ?? const [])) if (p != photoId) p,
              ],
            },
        ];
        tx.update(r.reference, {'lines': lines, ...stamp});
      }
      tx.delete(photo.reference);
      _log(tx, logRef,
          by: by,
          kind: DeletedKind.photo,
          id: photoId,
          label: tickets.isEmpty ? photoId : tickets.first.number,
          ticketIds: [for (final t in tickets) t.id]);
    });
  }

  // ------------------------------------------------------- reference data

  Future<void> _deleteSimple(
    Actor by, {
    required String collection,
    required String id,
    required String kind,
    required String Function(Map<String, dynamic> data) label,
    List<String> Function(Map<String, dynamic> data)? alsoPhotos,
  }) {
    _requireAdmin(by);
    return _db.runTransaction((tx) async {
      final s = await _mustGet(tx, _col(collection).doc(id));
      final data = s.data()!;
      final logRef = newLogRef(_db);
      tx.delete(s.reference);
      for (final p in alsoPhotos?.call(data) ?? const <String>[]) {
        tx.delete(_col(Col.photos).doc(p));
      }
      _log(tx, logRef, by: by, kind: kind, id: id, label: label(data));
    });
  }

  @override
  Future<void> productRef({required Actor by, required String docId}) => _deleteSimple(by,
      collection: Col.productRefs,
      id: docId,
      kind: DeletedKind.productRef,
      label: (d) => d['ref'] as String? ?? docId);

  @override
  Future<void> user({required Actor by, required String uid}) {
    if (uid == by.uid) return Future.error(const WorkflowError(WorkflowErrorCode.invalidInput, 'self'));
    return _deleteSimple(by,
        collection: Col.users,
        id: uid,
        kind: DeletedKind.user,
        label: (d) => d['displayName'] as String? ?? uid);
  }

  @override
  Future<void> agent({required Actor by, required String agentId}) => _deleteSimple(by,
      collection: Col.soficlefAgents,
      id: agentId,
      kind: DeletedKind.agent,
      label: (d) => SoficlefAgent.fromMap(d, id: agentId).fullName);

  @override
  Future<void> returnDoc({required Actor by, required String returnId}) => _deleteSimple(by,
      collection: Col.returns,
      id: returnId,
      kind: DeletedKind.returnDoc,
      label: (d) => d['docNumber'] as String? ?? returnId,
      alsoPhotos: (d) => {
            ...List<String>.from(d['scanPhotoIds'] as List? ?? const []),
            if (d['scanPhotoId'] is String) d['scanPhotoId'] as String,
          }.toList());

  @override
  Future<void> shipment({required Actor by, required String bonNumber}) async {
    _requireAdmin(by);
    final busy = await _col(Col.tickets)
        .where('currentBon', isEqualTo: bonNumber)
        .where('status', isEqualTo: TicketStatus.atSoficlef.wire)
        .limit(1)
        .get();
    if (busy.docs.isNotEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, bonBusyDetail);
    await _deleteSimple(by,
        collection: Col.shipments,
        id: bonNumber,
        kind: DeletedKind.shipment,
        label: (_) => bonNumber,
        alsoPhotos: (d) => [if (d['scanPhotoId'] is String) d['scanPhotoId'] as String]);
  }
}
