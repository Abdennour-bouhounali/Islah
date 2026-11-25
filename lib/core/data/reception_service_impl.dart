import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'search_index.dart';

/// Creates a reception and its tickets in one transaction.
///
/// Photos: each one is a `photos/{id}` document (a JPEG Blob of up to ~300 KB).
/// A Firestore request is limited to ~10 MB and a transaction to 500 writes,
/// and a transaction that retries resends its whole payload. So:
///  * if the photos fit in [inlinePhotoBytesLimit] (default 3 MB) and the
///    total write count stays within the limit, they are written inside the
///    reception transaction (all or nothing);
///  * otherwise they are written first, in batches of at most
///    [inlinePhotoBytesLimit] bytes, BEFORE the transaction. If the
///    transaction then fails, those photo documents stay orphaned (nothing
///    references them). That is accepted: it is rare, costs only storage,
///    and nothing is ever deleted in this app anyway.
class FirestoreReceptionService implements ReceptionService {
  FirestoreReceptionService(this._db, {this.inlinePhotoBytesLimit = 3 * 1024 * 1024, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final int inlinePhotoBytesLimit;
  final DateTime Function() _clock;

  static const int maxQtyPerLine = 50;
  static final RegExp _phoneRe = RegExp(r'^[0-9]{9,10}$');
  static const int _maxWritesPerTransaction = 500;

  @override
  Future<Reception> create({
    required Actor by,
    String? customerId,
    CustomerInput? newCustomer,
    required List<ReceptionLineInput> lines,
  }) async {
    // ---- validation -------------------------------------------------------
    if ((customerId == null) == (newCustomer == null)) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'customerId xor newCustomer');
    }
    if (customerId != null && customerId.trim().isEmpty) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'customerId');
    }
    if (lines.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'lines');
    final clean = <_Line>[];
    for (final l in lines) {
      final ref = l.ref.trim().toUpperCase();
      if (ref.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'ref');
      if (l.qty < 1 || l.qty > maxQtyPerLine) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'qty');
      final fault = l.fault?.trim();
      clean.add(_Line(ref, l.qty, (fault == null || fault.isEmpty) ? null : fault, l.photos));
    }
    _NewCustomer? nc;
    if (newCustomer != null) {
      final name = newCustomer.name.trim();
      final phone = normalizePhone(newCustomer.phone);
      // Same shape as the customerPhones/{phone} rule: 10 digits (mobile) or 9 (landline).
      if (name.isEmpty || !_phoneRe.hasMatch(phone)) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'customer');
      }
      nc = _NewCustomer(name, phone, newCustomer.hasWhatsapp, newCustomer.wilaya, newCustomer.commune.trim());
    }

    final units = clean.fold<int>(0, (s, l) => s + l.qty);
    final refs = {for (final l in clean) l.ref};
    final allPhotos = [for (final l in clean) ...l.photos];
    final photoBytes = allPhotos.fold<int>(0, (s, p) => s + p.lengthInBytes);
    // counter + reception + tickets + productRefs + customer (+ phone index) + logs
    final baseWrites = 1 + 1 + units + refs.length + (nc == null ? 1 : 2) + (nc == null ? 1 : 2);
    if (baseWrites > _maxWritesPerTransaction) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
    }

    // ---- ids decided up front ---------------------------------------------
    final receptionRef = _db.collection(Col.receptions).doc();
    final photoCol = _db.collection(Col.photos);
    final linePhotoIds = <List<String>>[];
    final photoDocs = <(DocumentReference<Map<String, dynamic>>, Uint8List)>[];
    for (final l in clean) {
      final ids = <String>[];
      for (final p in l.photos) {
        final ref = photoCol.doc();
        ids.add(ref.id);
        photoDocs.add((ref, p));
      }
      linePhotoIds.add(ids);
    }
    Map<String, dynamic> photoData(Uint8List bytes) => {
          'bytes': Blob(bytes),
          'kind': 'device',
          'receptionId': receptionRef.id,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': by.uid,
        };

    final inlinePhotos =
        photoBytes <= inlinePhotoBytesLimit && baseWrites + photoDocs.length <= _maxWritesPerTransaction;
    if (!inlinePhotos) {
      await _writePhotosBefore(photoDocs, photoData);
    }

    final now = _clock();
    final year = now.year;
    final counterRef = _db.collection(Col.counters).doc('receptions-$year');
    final customersCol = _db.collection(Col.customers);
    final phonesCol = _db.collection(Col.customerPhones);
    final refsCol = _db.collection(Col.productRefs);
    final ticketsCol = _db.collection(Col.tickets);

    return _db.runTransaction<Reception>((tx) async {
      // ---- reads (all before any write) -----------------------------------
      final counterSnap = await tx.get(counterRef);
      DocumentSnapshot<Map<String, dynamic>>? customerSnap;
      DocumentReference<Map<String, dynamic>> customerRef;
      if (nc != null) {
        final phoneSnap = await tx.get(phonesCol.doc(nc.phone));
        if (phoneSnap.exists) {
          throw WorkflowError(WorkflowErrorCode.phoneExists, phoneSnap.data()?['customerId'] as String?);
        }
        customerRef = customersCol.doc();
      } else {
        customerRef = customersCol.doc(customerId!.trim());
        customerSnap = await tx.get(customerRef);
        if (!customerSnap.exists) throw WorkflowError(WorkflowErrorCode.notFound, customerId);
      }
      final refSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final r in refs) {
        refSnaps[r] = await tx.get(refsCol.doc(productRefDocId(r)));
      }

      // ---- derived values ---------------------------------------------------
      final seq = (counterSnap.data()?['next'] as num?)?.toInt() ?? 1;
      final number = 'R${(year % 100).toString().padLeft(2, '0')}-${seq.toString().padLeft(4, '0')}';
      final snap = nc != null
          ? CustomerSnap(
              id: customerRef.id,
              name: nc.name,
              phone: nc.phone,
              hasWhatsapp: nc.hasWhatsapp,
              wilaya: nc.wilaya,
              commune: nc.commune,
            )
          : Customer.fromMap(customerRef.id, customerSnap!.data()!).snap;

      final ticketRefs = [for (var i = 0; i < units; i++) ticketsCol.doc()];
      final ticketIds = [for (final r in ticketRefs) r.id];

      // ---- writes -------------------------------------------------------------
      final logId = writeLog(tx, _db,
          by: by,
          action: LogAction.receptionCreate,
          entity: LogEntity(type: 'reception', id: receptionRef.id, label: number),
          ticketIds: ticketIds,
          data: {'number': number, 'customer': snap.name, 'units': units});

      if (counterSnap.exists) {
        tx.update(counterRef, {'next': seq + 1});
      } else {
        tx.set(counterRef, {'next': seq + 1});
      }

      if (nc != null) {
        final customerLogId = writeLog(tx, _db,
            by: by,
            action: LogAction.customerCreate,
            entity: LogEntity(type: 'customer', id: customerRef.id, label: nc.name),
            data: {'name': nc.name, 'phone': nc.phone, 'commune': nc.commune});
        tx.set(customerRef, {
          'name': nc.name,
          'phone': nc.phone,
          'hasWhatsapp': nc.hasWhatsapp,
          'wilaya': nc.wilaya,
          'commune': nc.commune,
          'search': customerTokens(name: nc.name, phone: nc.phone, commune: nc.commune),
          'receptionCount': 1,
          'lastVisitAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': by.uid,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': by.uid,
          'lastLogId': customerLogId,
        });
        tx.set(phonesCol.doc(nc.phone), {'customerId': customerRef.id});
      } else {
        tx.update(customerRef, {
          'receptionCount': FieldValue.increment(1),
          'lastVisitAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': by.uid,
          'lastLogId': logId,
        });
      }

      if (inlinePhotos) {
        for (final (ref, bytes) in photoDocs) {
          tx.set(ref, photoData(bytes));
        }
      }

      final receptionLines = <ReceptionLine>[];
      var k = 0;
      for (var li = 0; li < clean.length; li++) {
        final l = clean[li];
        final photoIds = linePhotoIds[li];
        receptionLines.add(ReceptionLine(ref: l.ref, qty: l.qty, fault: l.fault, photoIds: photoIds));
        for (var q = 0; q < l.qty; q++) {
          final ref = ticketRefs[k];
          k++;
          final tNumber = '$number-$k';
          tx.set(ref, {
            'number': tNumber,
            'receptionId': receptionRef.id,
            'receptionNumber': number,
            'index': k,
            'status': TicketStatus.received.wire,
            'missing': false,
            'customer': snap.toMap(),
            'productRef': l.ref,
            'fault': l.fault,
            'photoIds': photoIds,
            'receivedAt': FieldValue.serverTimestamp(),
            'cycles': const <Object>[],
            'cycleCount': 0,
            'currentBon': null,
            'shopCheck': null,
            'search': ticketTokens(
              number: tNumber,
              receptionNumber: number,
              customerName: snap.name,
              customerPhone: snap.phone,
              productRef: l.ref,
            ),
            'createdBy': by.uid,
            'updatedAt': FieldValue.serverTimestamp(),
            'updatedBy': by.uid,
            'lastLogId': logId,
          });
        }
      }

      final perRef = <String, int>{};
      for (final l in clean) {
        perRef[l.ref] = (perRef[l.ref] ?? 0) + 1;
      }
      // Read above, so a concurrent first use of the same ref makes the transaction retry.
      for (final e in perRef.entries) {
        final s = refSnaps[e.key]!;
        if (s.exists) {
          tx.update(s.reference, {'count': FieldValue.increment(e.value)});
        } else {
          tx.set(s.reference, {'ref': e.key, 'count': e.value});
        }
      }

      final counts = {TicketStatus.received.wire: units};
      tx.set(receptionRef, {
        'number': number,
        'customer': snap.toMap(),
        'lines': [for (final l in receptionLines) l.toMap()],
        'ticketIds': ticketIds,
        'counts': counts,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': by.uid,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by.uid,
        'lastLogId': logId,
      });

      return Reception(
        id: receptionRef.id,
        number: number,
        customer: snap,
        lines: receptionLines,
        ticketIds: ticketIds,
        counts: counts,
        createdAt: now,
        createdBy: by.uid,
      );
    });
  }

  Future<void> _writePhotosBefore(
    List<(DocumentReference<Map<String, dynamic>>, Uint8List)> photos,
    Map<String, dynamic> Function(Uint8List) data,
  ) async {
    var batch = _db.batch();
    var bytes = 0;
    var ops = 0;
    for (final (ref, p) in photos) {
      if (ops > 0 && (bytes + p.lengthInBytes > inlinePhotoBytesLimit || ops >= _maxWritesPerTransaction)) {
        await batch.commit();
        batch = _db.batch();
        bytes = 0;
        ops = 0;
      }
      batch.set(ref, data(p));
      bytes += p.lengthInBytes;
      ops++;
    }
    if (ops > 0) await batch.commit();
  }
}

/// Document id for `productRefs/` from a reference that may contain `/`
/// (e.g. "PCM9-35/3" -> "PCM9-35%2F3"). Injective; the real ref is kept in
/// the `ref` field.
String productRefDocId(String ref) {
  var id = Uri.encodeComponent(ref).replaceAll('.', '%2E');
  if (id.startsWith('__') && id.endsWith('__')) id = id.replaceAll('_', '%5F');
  return id;
}

class _Line {
  const _Line(this.ref, this.qty, this.fault, this.photos);
  final String ref;
  final int qty;
  final String? fault;
  final List<Uint8List> photos;
}

class _NewCustomer {
  const _NewCustomer(this.name, this.phone, this.hasWhatsapp, this.wilaya, this.commune);
  final String name;
  final String phone;
  final bool hasWhatsapp;
  final int wilaya;
  final String commune;
}
