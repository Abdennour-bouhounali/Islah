/// Admin-only corrections.
///
/// The employees move a device only along the status table and never rewrite
/// what was entered. The admin can: correct a device's reference, fault and
/// photos; put a device in any status; correct a bon (number, date, agent) and
/// add or take out devices; correct a return document (number, date) and the
/// verdict of one of its devices.
///
/// Every correction is one transaction that also writes one `admin.edit` log
/// line (who, when, what, before and after), and keeps the copies in step: the
/// order's lines and counters, the lines and counters of the bons, the cycles
/// of the devices, the units of the return documents.
///
/// Corrections are plain transactions: they need a connection.
library;

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'reception_service_impl.dart' show productRefDocId;
import 'search_index.dart';
import 'soficlef_common.dart';
import 'ticket_transitions.dart';

/// `logs.action` of an admin correction. Only admins may write it (rules).
const String adminEditAction = 'admin.edit';

/// `data.kind` of an [adminEditAction] line.
abstract final class EditKind {
  static const deviceInfo = 'device.info';
  static const deviceStatus = 'device.status';
  static const bonHeader = 'bon.header';
  static const bonAdd = 'bon.add';
  static const bonRemove = 'bon.remove';
  static const returnHeader = 'return.header';
  static const returnVerdict = 'return.verdict';
}

/// `WorkflowError.detail` values the screens translate.
abstract final class EditRefusal {
  /// "At SOFICLEF" asked for a device that never left on a bon.
  static const noBon = 'edit-no-bon';

  /// The device already has a verdict on this bon: correct the return first.
  static const returned = 'edit-returned';

  /// A bon cannot be left empty: delete it instead.
  static const lastUnit = 'edit-last-unit';

  /// A later return document took over this device: nothing to correct here.
  static const superseded = 'edit-superseded';

  /// The device moved on since this return: NO LIVRE cannot be changed any more.
  static const movedOn = 'edit-moved-on';
}

/// Photos one correction may add to a device.
const int maxNewPhotosPerEdit = 5;

abstract interface class AdminEdit {
  /// Corrects what was typed at the counter. [newPhotos] are compressed JPEGs
  /// added to the device (a photo is removed with the admin's delete).
  /// The order's lines, the lines of the bons that carried the device and the
  /// units of its return documents follow the new reference.
  Future<void> deviceInfo({
    required Actor by,
    required String ticketId,
    required String productRef,
    String? fault,
    List<Uint8List> newPhotos = const [],
  });

  /// Puts the device in [status] whatever the status table says ([missing] =
  /// NO LIVRE, only with `at_soficlef`). [reason] is required and logged.
  ///
  /// The bon follows: a device forced out of SOFICLEF counts as back on its
  /// bon; a device forced back to SOFICLEF loses the verdict of its last trip
  /// and its bon reopens. Throws [EditRefusal.noBon] when it never left.
  Future<void> deviceStatus({
    required Actor by,
    required String ticketId,
    required TicketStatus status,
    bool missing = false,
    required String reason,
  });

  /// Corrects the number, the date and the agent of a bon. A new number moves
  /// the bon ([WorkflowErrorCode.duplicateBon] when it is taken) and follows
  /// in the devices' cycles and in the return documents.
  Future<void> bonHeader({
    required Actor by,
    required String bonNumber,
    required String newNumber,
    required DateTime date,
    required SoficlefAgent agent,
  });

  /// Adds devices waiting to be sent (`received` / `to_resend`) to an existing
  /// bon: they leave with it ([WorkflowErrorCode.stale] otherwise).
  Future<void> bonAdd({required Actor by, required String bonNumber, required List<String> ticketIds});

  /// Takes devices out of a bon as if they had never left with it. Only
  /// devices still at SOFICLEF without a verdict ([EditRefusal.returned]
  /// otherwise), and never the last one ([EditRefusal.lastUnit]).
  Future<void> bonRemove({required Actor by, required String bonNumber, required List<String> ticketIds});

  /// Corrects the number and the date of a return document.
  Future<void> returnHeader({
    required Actor by,
    required String returnId,
    required String docNumber,
    required DateTime date,
  });

  /// Corrects what SOFICLEF decided for one device of a return document.
  /// While the device is still where that verdict put it, its status follows
  /// the new verdict. Once it moved on (delivered, sent again...) only the
  /// history is corrected, and NO LIVRE can no longer be set or lifted
  /// ([EditRefusal.movedOn]).
  Future<void> returnVerdict({
    required Actor by,
    required String returnId,
    required String ticketId,
    required Verdict verdict,
    String? intervention,
  });
}

class FirestoreAdminEdit implements AdminEdit {
  FirestoreAdminEdit(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> _col(String name) => _db.collection(name);

  static void _requireAdmin(Actor by) {
    if (by.role != UserRole.admin) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'admin only');
  }

  static Map<String, Object?> _stamp(Actor by, String logId) => {
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by.uid,
        'lastLogId': logId,
      };

  Future<DocumentSnapshot<Map<String, dynamic>>> _mustGet(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    final s = await tx.get(ref);
    if (!s.exists || s.data() == null) throw WorkflowError(WorkflowErrorCode.notFound, ref.id);
    return s;
  }

  void _log(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref, {
    required Actor by,
    required String kind,
    required LogEntity entity,
    List<String> ticketIds = const [],
    Map<String, dynamic> data = const {},
    Map<String, dynamic> changes = const {},
  }) {
    writeLog(tx, _db,
        ref: ref,
        by: by,
        action: adminEditAction,
        entity: entity,
        ticketIds: ticketIds,
        data: {'kind': kind, ...data},
        changes: changes);
  }

  static List<Map<String, dynamic>> _maps(Object? list) => [
        for (final m in (list as List? ?? const [])) Map<String, dynamic>.from(m as Map),
      ];

  /// `returnedCount` moved by [delta], kept inside the bon, with the matching open/closed state.
  static Map<String, Object?> _bonCounters(Map<String, dynamic> d, int delta, {int? unitCount}) {
    final units = unitCount ?? (d['unitCount'] as num?)?.toInt() ?? (d['ticketIds'] as List? ?? const []).length;
    final returned = (((d['returnedCount'] as num?)?.toInt() ?? 0) + delta).clamp(0, units);
    return {'returnedCount': returned, 'status': returned >= units ? 'closed' : 'open'};
  }

  /// Bon lines with [ticketId] under [ref] (taken out of any other line).
  static List<Map<String, dynamic>> _bonLinesWith(Object? raw, String ticketId, String? ref) {
    final lines = <Map<String, dynamic>>[];
    for (final m in _maps(raw)) {
      final ids = [for (final id in List<String>.from(m['ticketIds'] as List? ?? const [])) if (id != ticketId) id];
      if (ids.isEmpty) continue;
      lines.add({...m, 'ticketIds': ids, 'qty': ids.length});
    }
    if (ref == null) return lines;
    final i = lines.indexWhere((l) => l['ref'] == ref);
    if (i >= 0) {
      final ids = [...List<String>.from(lines[i]['ticketIds'] as List), ticketId];
      lines[i] = {...lines[i], 'ticketIds': ids, 'qty': ids.length};
    } else {
      lines.add(ShipmentLine(ref: ref, ticketIds: [ticketId]).toMap());
    }
    return lines;
  }

  /// One update per order: the counter increments of [deltas] plus the stamp.
  void _writeCounts(Transaction tx, Map<String, Map<String, int>> deltas, Map<String, Object?> stamp) {
    for (final e in deltas.entries) {
      if (e.key.isEmpty) continue;
      tx.update(_col(Col.receptions).doc(e.key), {
        for (final d in e.value.entries)
          if (d.value != 0) 'counts.${d.key}': FieldValue.increment(d.value),
        ...stamp,
      });
    }
  }

  /// Notes the counter change of one device going to ([to], [toMissing]).
  static void _count(
    Map<String, Map<String, int>> deltas,
    Ticket t, {
    required TicketStatus to,
    required bool toMissing,
  }) {
    final d = deltas.putIfAbsent(t.receptionId, () => {});
    if (to != t.status) {
      d[t.status.wire] = (d[t.status.wire] ?? 0) - 1;
      d[to.wire] = (d[to.wire] ?? 0) + 1;
    }
    if (toMissing != t.missing) d[missingCountKey] = (d[missingCountKey] ?? 0) + (toMissing ? 1 : -1);
  }

  static const _returnFields = [
    'verdict',
    'intervention',
    'returnId',
    'returnDocNumber',
    'returnedAt',
    'repairDate',
    'shopCheck',
    'shopCheckNote',
  ];

  // ---------------------------------------------------------------- device

  @override
  Future<void> deviceInfo({
    required Actor by,
    required String ticketId,
    required String productRef,
    String? fault,
    List<Uint8List> newPhotos = const [],
  }) async {
    _requireAdmin(by);
    final newRef = productRef.trim();
    if (newRef.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'productRef');
    final newFault = cleanText(fault);
    if (newPhotos.length > maxNewPhotosPerEdit) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'photos');
    newPhotos.forEach(checkScan);
    final photoRefs = [for (final _ in newPhotos) _col(Col.photos).doc()];

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final t = (await readTickets(tx, _db, [ticketId])).single;
      final old = t.ticket;
      final refChanged = newRef != old.productRef;
      final faultChanged = newFault != cleanText(old.fault);
      if (!refChanged && !faultChanged && newPhotos.isEmpty) return;

      final recSnap = old.receptionId.isEmpty ? null : await tx.get(_col(Col.receptions).doc(old.receptionId));
      final bonSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      final returnSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      DocumentSnapshot<Map<String, dynamic>>? refSnap;
      if (refChanged) {
        for (final b in {for (final c in old.cycles) c.bonNumber}..remove('')) {
          bonSnaps.add(await tx.get(_col(Col.shipments).doc(b)));
        }
        for (final r in {for (final c in old.cycles) c.returnId}.whereType<String>()) {
          returnSnaps.add(await tx.get(_col(Col.returns).doc(r)));
        }
        refSnap = await tx.get(_col(Col.productRefs).doc(productRefDocId(newRef)));
      }

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      final photoIds = [...old.photoIds, for (final r in photoRefs) r.id];

      for (var i = 0; i < photoRefs.length; i++) {
        tx.set(photoRefs[i], {
          'bytes': Blob(newPhotos[i]),
          'kind': 'device',
          'receptionId': old.receptionId,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': by.uid,
        });
      }

      tx.update(t.ref, {
        'productRef': newRef,
        'fault': newFault,
        'photoIds': photoIds,
        'search': ticketTokens(
          number: old.number,
          receptionNumber: old.receptionNumber,
          customerName: old.customer.name,
          customerPhone: old.customer.phone,
          productRef: newRef,
        ),
        ...stamp,
      });

      // The order: the unit leaves its line and joins the line of its new reference and fault.
      if (recSnap != null && recSnap.exists && recSnap.data() != null) {
        final lines = _maps(recSnap.data()!['lines']);
        bool has(Map<String, dynamic> l) => ((l['qty'] as num?) ?? 0) > 0;
        String? faultOf(Map<String, dynamic> l) => cleanText(l['fault'] as String?);
        var from = lines.lastIndexWhere((l) => has(l) && l['ref'] == old.productRef && faultOf(l) == cleanText(old.fault));
        if (from < 0) from = lines.lastIndexWhere((l) => has(l) && l['ref'] == old.productRef);
        if (from >= 0) lines[from]['qty'] = (lines[from]['qty'] as num).toInt() - 1;
        final to = lines.indexWhere((l) => l['ref'] == newRef && faultOf(l) == newFault);
        if (to >= 0) {
          lines[to]['qty'] = ((lines[to]['qty'] as num?) ?? 0).toInt() + 1;
          lines[to]['photoIds'] = {...List<String>.from(lines[to]['photoIds'] as List? ?? const []), ...photoIds}.toList();
        } else {
          final line = ReceptionLine(ref: newRef, qty: 1, fault: newFault, photoIds: photoIds).toMap();
          from >= 0 ? lines.insert(from + 1, line) : lines.add(line);
        }
        tx.update(recSnap.reference, {
          'lines': [for (final l in lines) if (has(l)) l],
          ...stamp,
        });
      }

      for (final s in bonSnaps) {
        if (!s.exists || s.data() == null) continue;
        tx.update(s.reference, {'lines': _bonLinesWith(s.data()!['lines'], t.id, newRef), ...stamp});
      }
      for (final s in returnSnaps) {
        if (!s.exists || s.data() == null) continue;
        tx.update(s.reference, {
          'units': [
            for (final u in _maps(s.data()!['units'])) u['ticketId'] == t.id ? {...u, 'ref': newRef} : u,
          ],
          ...stamp,
        });
      }
      if (refSnap != null) {
        if (refSnap.exists) {
          tx.update(refSnap.reference, {'count': FieldValue.increment(1)});
        } else {
          tx.set(refSnap.reference, {'ref': newRef, 'count': 1});
        }
      }

      _log(tx, logRef,
          by: by,
          kind: EditKind.deviceInfo,
          entity: LogEntity(type: 'ticket', id: t.id, label: old.number),
          ticketIds: [t.id],
          changes: {
            if (refChanged) 'productRef': [old.productRef, newRef],
            if (faultChanged) 'fault': [old.fault, newFault],
            if (newPhotos.isNotEmpty) 'photos': [old.photoIds.length, photoIds.length],
          });
    });
  }

  @override
  Future<void> deviceStatus({
    required Actor by,
    required String ticketId,
    required TicketStatus status,
    bool missing = false,
    required String reason,
  }) async {
    _requireAdmin(by);
    final why = cleanText(reason);
    if (why == null) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'reason');
    final toMissing = status == TicketStatus.atSoficlef && missing;
    final now = Timestamp.fromDate(_clock());

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final t = (await readTickets(tx, _db, [ticketId])).single;
      final old = t.ticket;
      if (old.status == status && old.missing == toMissing) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'same');
      }
      final wasThere = old.status == TicketStatus.atSoficlef;
      final goesThere = status == TicketStatus.atSoficlef;
      final cycles = t.cyclesCopy();
      final last = cycles.isEmpty ? null : cycles.last;
      if (goesThere && last == null) throw const WorkflowError(WorkflowErrorCode.invalidInput, EditRefusal.noBon);
      final bon = last?['bonNumber'] as String? ?? '';
      final bonSnap = (wasThere != goesThere && bon.isNotEmpty) ? await tx.get(_col(Col.shipments).doc(bon)) : null;

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      final fields = <String, Object?>{};
      var bonDelta = 0;

      if (wasThere && !goesThere && last != null && last['returnedAt'] == null) {
        // Out of SOFICLEF by decision: the trip is over, without a verdict.
        last['returnedAt'] = now;
        bonDelta = 1;
      } else if (!wasThere && goesThere) {
        // Back to SOFICLEF: the last trip is open again.
        if (last!['returnedAt'] != null) bonDelta = -1;
        for (final f in _returnFields) {
          last[f] = null;
        }
        fields.addAll({'currentBon': bon, 'shopCheck': null, 'notifiedAt': null, 'notifiedVia': null});
      } else if (wasThere && goesThere && !toMissing && last != null && last['verdict'] == Verdict.noLivre.wire) {
        // NO LIVRE lifted: SOFICLEF still has it, nothing was decided.
        for (final f in const ['verdict', 'intervention', 'returnId', 'returnDocNumber']) {
          last[f] = null;
        }
      }

      if (status == TicketStatus.cancelled) fields['cancelReason'] = why;
      if (old.status == TicketStatus.cancelled && status != TicketStatus.cancelled) fields['cancelReason'] = null;
      if (status == TicketStatus.delivered) {
        fields['outcome'] = old.status.isHandover ? old.status.wire : null;
        fields['delivery'] = {
          'at': FieldValue.serverTimestamp(),
          'mode': 'pickup',
          'to': old.customer.name,
          'note': why,
          'by': by.toMap(),
        };
      }

      tx.update(t.ref, {
        ...fields,
        'status': status.wire,
        'missing': toMissing,
        'cycles': cycles,
        'cycleCount': cycles.length,
        ...stamp,
      });

      final deltas = <String, Map<String, int>>{};
      _count(deltas, old, to: status, toMissing: toMissing);
      _writeCounts(tx, deltas, stamp);

      if (bonSnap != null && bonSnap.exists && bonSnap.data() != null && bonDelta != 0) {
        tx.update(bonSnap.reference, {..._bonCounters(bonSnap.data()!, bonDelta), ...stamp});
      }

      _log(tx, logRef,
          by: by,
          kind: EditKind.deviceStatus,
          entity: LogEntity(type: 'ticket', id: t.id, label: old.number),
          ticketIds: [t.id],
          data: {
            'reason': why,
            'from': DisplayStatus.of(old.status, missing: old.missing).name,
            'to': DisplayStatus.of(status, missing: toMissing).name,
          },
          changes: {
            if (old.status != status) 'status': [old.status.wire, status.wire],
            if (old.missing != toMissing) 'missing': [old.missing, toMissing],
          });
    });
  }

  // ------------------------------------------------------------------- bon

  @override
  Future<void> bonHeader({
    required Actor by,
    required String bonNumber,
    required String newNumber,
    required DateTime date,
    required SoficlefAgent agent,
  }) async {
    _requireAdmin(by);
    final number = newNumber.trim();
    if (number.isEmpty || !isValidDocId(number)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'bonNumber');
    final cleanedAgent = cleanAgent(agent);
    final renamed = number != bonNumber;
    // The return documents that name the bon (a query cannot run inside the transaction).
    final returnIds = renamed
        ? [for (final d in (await _col(Col.returns).where('bonNumbers', arrayContains: bonNumber).get()).docs) d.id]
        : const <String>[];

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final oldSnap = await _mustGet(tx, _col(Col.shipments).doc(bonNumber));
      final d = oldSnap.data()!;
      final newRef = _col(Col.shipments).doc(number);
      if (renamed && (await tx.get(newRef)).exists) throw WorkflowError(WorkflowErrorCode.duplicateBon, number);

      final oldDate = tsToDate(d['date']);
      final oldAgent = SoficlefAgent.fromMap(Map<String, dynamic>.from(d['agent'] as Map? ?? const {}));
      final dateChanged = oldDate == null || !oldDate.isAtSameMomentAs(date);
      final ids = List<String>.from(d['ticketIds'] as List? ?? const []);
      if (ids.length + returnIds.length + 5 > maxWritesPerTransaction) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
      }
      // Devices deleted since are simply skipped.
      final ticketSnaps = (renamed || dateChanged)
          ? await Future.wait([for (final id in ids) tx.get(_col(Col.tickets).doc(id))])
          : const <DocumentSnapshot<Map<String, dynamic>>>[];
      final returnSnaps = [for (final id in returnIds) await tx.get(_col(Col.returns).doc(id))];
      final agentTx = await AgentTx.read(tx, _db, cleanedAgent);
      final agentChanged = agentTx.agent.id != oldAgent.id ||
          agentTx.agent.fullName != oldAgent.fullName ||
          agentTx.agent.phone != oldAgent.phone;
      if (!renamed && !dateChanged && !agentChanged) return;

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      final sentAt = Timestamp.fromDate(date);

      for (final s in ticketSnaps) {
        final data = s.data();
        if (!s.exists || data == null) continue;
        final cycles = _maps(data['cycles']);
        var touched = false;
        for (final c in cycles) {
          if (c['bonNumber'] != bonNumber) continue;
          c['bonNumber'] = number;
          c['sentAt'] = sentAt;
          touched = true;
        }
        if (!touched && data['currentBon'] != bonNumber) continue;
        tx.update(s.reference, {
          'cycles': cycles,
          if (data['currentBon'] == bonNumber) 'currentBon': number,
          ...stamp,
        });
      }
      for (final s in returnSnaps) {
        final data = s.data();
        if (!s.exists || data == null) continue;
        tx.update(s.reference, {
          'bonNumbers': [
            for (final b in List<String>.from(data['bonNumbers'] as List? ?? const [])) b == bonNumber ? number : b,
          ],
          'units': [
            for (final u in _maps(data['units'])) u['bonNumber'] == bonNumber ? {...u, 'bonNumber': number} : u,
          ],
          ...stamp,
        });
      }

      agentTx.write(tx, by);
      final header = {'bonNumber': number, 'date': sentAt, 'agent': agentTx.agent.toMap(), ...stamp};
      if (renamed) {
        tx.set(newRef, {...d, ...header});
        tx.delete(oldSnap.reference);
      } else {
        tx.update(oldSnap.reference, header);
      }

      _log(tx, logRef,
          by: by,
          kind: EditKind.bonHeader,
          entity: LogEntity(type: 'shipment', id: number, label: number),
          ticketIds: ids,
          data: {'bonNumber': number},
          changes: {
            if (renamed) 'bonNumber': [bonNumber, number],
            if (dateChanged) 'date': [d['date'], sentAt],
            if (agentChanged) 'agent': [oldAgent.fullName, agentTx.agent.fullName],
          });
    });
  }

  static List<String> _ids(List<String> ticketIds) {
    final ids = {for (final id in ticketIds) id.trim()}.toList();
    if (ids.isEmpty || ids.any((id) => id.isEmpty)) {
      throw const WorkflowError(WorkflowErrorCode.invalidInput, 'ticketIds');
    }
    return ids;
  }

  @override
  Future<void> bonAdd({required Actor by, required String bonNumber, required List<String> ticketIds}) async {
    _requireAdmin(by);
    final ids = _ids(ticketIds);

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final bonSnap = await _mustGet(tx, _col(Col.shipments).doc(bonNumber));
      final d = bonSnap.data()!;
      final tickets = await readTickets(tx, _db, ids);
      final onBon = List<String>.from(d['ticketIds'] as List? ?? const []);
      for (final t in tickets) {
        if (onBon.contains(t.id)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'already on bon');
        if (!t.ticket.status.isToSend) throw const WorkflowError.stale();
      }
      if (ids.length * 2 + 3 > maxWritesPerTransaction) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
      }
      final sentAt = d['date'] is Timestamp ? d['date'] as Timestamp : Timestamp.fromDate(_clock());

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      final deltas = <String, Map<String, int>>{};
      var lines = _maps(d['lines']);
      for (final t in tickets) {
        final cycles = t.cyclesCopy();
        final prevN = cycles.isEmpty ? 0 : ((cycles.last['n'] as num?)?.toInt() ?? cycles.length);
        cycles.add({...Cycle(n: prevN + 1, bonNumber: bonNumber, sentAt: sentAt.toDate()).toMap(), 'sentAt': sentAt});
        tx.update(t.ref, {
          'status': TicketStatus.atSoficlef.wire,
          'missing': false,
          'cycles': cycles,
          'cycleCount': cycles.length,
          'currentBon': bonNumber,
          'shopCheck': null,
          'notifiedAt': null,
          'notifiedVia': null,
          ...stamp,
        });
        _count(deltas, t.ticket, to: TicketStatus.atSoficlef, toMissing: false);
        lines = _bonLinesWith(lines, t.id, t.ticket.productRef);
      }
      _writeCounts(tx, deltas, stamp);

      final all = [...onBon, ...ids];
      tx.update(bonSnap.reference, {
        'ticketIds': all,
        'lines': lines,
        'unitCount': all.length,
        ..._bonCounters(d, 0, unitCount: all.length),
        ...stamp,
      });

      _log(tx, logRef,
          by: by,
          kind: EditKind.bonAdd,
          entity: LogEntity(type: 'shipment', id: bonNumber, label: bonNumber),
          ticketIds: ids,
          data: {'bonNumber': bonNumber, 'units': ids.length},
          changes: {
            'status': [null, TicketStatus.atSoficlef.wire],
          });
    });
  }

  @override
  Future<void> bonRemove({required Actor by, required String bonNumber, required List<String> ticketIds}) async {
    _requireAdmin(by);
    final ids = _ids(ticketIds);

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final bonSnap = await _mustGet(tx, _col(Col.shipments).doc(bonNumber));
      final d = bonSnap.data()!;
      final onBon = List<String>.from(d['ticketIds'] as List? ?? const []);
      if (ids.any((id) => !onBon.contains(id))) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'not on bon');
      final rest = [for (final id in onBon) if (!ids.contains(id)) id];
      if (rest.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, EditRefusal.lastUnit);
      final tickets = await readTickets(tx, _db, ids);
      for (final t in tickets) {
        final last = t.ticket.lastCycle;
        final stillOut = t.ticket.status == TicketStatus.atSoficlef &&
            !t.ticket.missing &&
            last != null &&
            last.bonNumber == bonNumber &&
            last.verdict == null &&
            last.returnedAt == null;
        if (!stillOut) throw const WorkflowError(WorkflowErrorCode.invalidInput, EditRefusal.returned);
      }

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      final deltas = <String, Map<String, int>>{};
      var lines = _maps(d['lines']);
      for (final t in tickets) {
        final cycles = t.cyclesCopy()..removeLast();
        // As before it left: never sent, or waiting to be sent again.
        final back = cycles.isEmpty ? TicketStatus.received : TicketStatus.toResend;
        tx.update(t.ref, {
          'status': back.wire,
          'missing': false,
          'cycles': cycles,
          'cycleCount': cycles.length,
          'currentBon': cycles.isEmpty ? null : cycles.last['bonNumber'],
          ...stamp,
        });
        _count(deltas, t.ticket, to: back, toMissing: false);
        lines = _bonLinesWith(lines, t.id, null);
      }
      _writeCounts(tx, deltas, stamp);

      tx.update(bonSnap.reference, {
        'ticketIds': rest,
        'lines': lines,
        'unitCount': rest.length,
        ..._bonCounters(d, 0, unitCount: rest.length),
        ...stamp,
      });

      _log(tx, logRef,
          by: by,
          kind: EditKind.bonRemove,
          entity: LogEntity(type: 'shipment', id: bonNumber, label: bonNumber),
          ticketIds: ids,
          data: {'bonNumber': bonNumber, 'units': ids.length},
          changes: {
            'status': [TicketStatus.atSoficlef.wire, null],
          });
    });
  }

  // ---------------------------------------------------------------- return

  @override
  Future<void> returnHeader({
    required Actor by,
    required String returnId,
    required String docNumber,
    required DateTime date,
  }) async {
    _requireAdmin(by);
    final number = cleanText(docNumber);
    if (number == null) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'docNumber');

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final snap = await _mustGet(tx, _col(Col.returns).doc(returnId));
      final d = snap.data()!;
      final oldDate = tsToDate(d['date']);
      final numberChanged = number != d['docNumber'];
      final dateChanged = oldDate == null || !oldDate.isAtSameMomentAs(date);
      if (!numberChanged && !dateChanged) return;
      final ids = {for (final u in _maps(d['units'])) u['ticketId'] as String? ?? ''}..remove('');
      if (ids.length + 2 > maxWritesPerTransaction) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, 'too many units');
      }
      final ticketSnaps = await Future.wait([for (final id in ids) tx.get(_col(Col.tickets).doc(id))]);

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      final returnedAt = Timestamp.fromDate(date);
      for (final s in ticketSnaps) {
        final data = s.data();
        if (!s.exists || data == null) continue;
        final cycles = _maps(data['cycles']);
        var touched = false;
        for (final c in cycles) {
          if (c['returnId'] != returnId) continue;
          c['returnDocNumber'] = number;
          if (c['returnedAt'] != null) c['returnedAt'] = returnedAt;
          touched = true;
        }
        if (touched) tx.update(s.reference, {'cycles': cycles, ...stamp});
      }
      tx.update(snap.reference, {'docNumber': number, 'date': returnedAt, ...stamp});

      _log(tx, logRef,
          by: by,
          kind: EditKind.returnHeader,
          entity: LogEntity(type: 'return', id: returnId, label: number),
          ticketIds: ids.toList(),
          data: {'docNumber': number},
          changes: {
            if (numberChanged) 'docNumber': [d['docNumber'], number],
            if (dateChanged) 'date': [d['date'], returnedAt],
          });
    });
  }

  @override
  Future<void> returnVerdict({
    required Actor by,
    required String returnId,
    required String ticketId,
    required Verdict verdict,
    String? intervention,
  }) async {
    _requireAdmin(by);
    final newIntervention = cleanText(intervention);

    await _db.runTransaction((tx) async {
      // ---- reads ----------------------------------------------------------
      final snap = await _mustGet(tx, _col(Col.returns).doc(returnId));
      final d = snap.data()!;
      final units = _maps(d['units']);
      final ui = units.indexWhere((u) => u['ticketId'] == ticketId);
      if (ui < 0) throw WorkflowError(WorkflowErrorCode.notFound, ticketId);
      final t = (await readTickets(tx, _db, [ticketId])).single;
      final old = t.ticket;
      final cycles = t.cyclesCopy();
      final ci = cycles.indexWhere((c) => c['returnId'] == returnId);
      if (ci < 0) throw const WorkflowError(WorkflowErrorCode.invalidInput, EditRefusal.superseded);
      final cycle = cycles[ci];
      final oldVerdict = Verdict.fromWire(units[ui]['verdict'] as String);
      final oldIntervention = cleanText(units[ui]['intervention'] as String?);
      if (oldVerdict == verdict && oldIntervention == newIntervention) return;

      final wasBack = oldVerdict != Verdict.noLivre;
      final isBack = verdict != Verdict.noLivre;
      // Still where the old verdict put it: its status follows the correction.
      final inPlace = ci == cycles.length - 1 &&
          (wasBack ? old.status == oldVerdict.resultStatus : old.status == TicketStatus.atSoficlef && old.missing);
      if (!inPlace && wasBack != isBack) {
        throw const WorkflowError(WorkflowErrorCode.invalidInput, EditRefusal.movedOn);
      }
      final bon = cycle['bonNumber'] as String? ?? '';
      final bonSnap = (wasBack != isBack && bon.isNotEmpty) ? await tx.get(_col(Col.shipments).doc(bon)) : null;

      // ---- writes ---------------------------------------------------------
      final logRef = newLogRef(_db);
      final stamp = _stamp(by, logRef.id);
      cycle['verdict'] = verdict.wire;
      cycle['intervention'] = newIntervention;
      if (wasBack != isBack) cycle['returnedAt'] = isBack ? d['date'] : null;

      final toStatus = !inPlace ? old.status : (isBack ? verdict.resultStatus! : TicketStatus.atSoficlef);
      final toMissing = !inPlace ? old.missing : !isBack;
      final moved = toStatus != old.status || toMissing != old.missing;
      if (moved) {
        // What was tested or announced was about the old verdict.
        cycle['shopCheck'] = null;
        cycle['shopCheckNote'] = null;
      }
      tx.update(t.ref, {
        'cycles': cycles,
        if (moved) ...{
          'status': toStatus.wire,
          'missing': toMissing,
          'shopCheck': null,
          'notifiedAt': null,
          'notifiedVia': null,
        },
        ...stamp,
      });
      if (moved) {
        final deltas = <String, Map<String, int>>{};
        _count(deltas, old, to: toStatus, toMissing: toMissing);
        _writeCounts(tx, deltas, stamp);
      }

      if (bonSnap != null && bonSnap.exists && bonSnap.data() != null) {
        tx.update(bonSnap.reference, {..._bonCounters(bonSnap.data()!, isBack ? 1 : -1), ...stamp});
      }

      units[ui] = {...units[ui], 'verdict': verdict.wire, 'intervention': newIntervention};
      final missingCount = units.where((u) => u['verdict'] == Verdict.noLivre.wire).length;
      tx.update(snap.reference, {
        'units': units,
        'receivedCount': units.length - missingCount,
        'missingCount': missingCount,
        ...stamp,
      });

      _log(tx, logRef,
          by: by,
          kind: EditKind.returnVerdict,
          entity: LogEntity(type: 'ticket', id: t.id, label: old.number),
          ticketIds: [t.id],
          data: {
            'docNumber': d['docNumber'],
            'returnId': returnId,
            'from': oldVerdict.wire,
            'to': verdict.wire,
          },
          changes: {
            if (oldVerdict != verdict) 'verdict': [oldVerdict.wire, verdict.wire],
            if (oldIntervention != newIntervention) 'intervention': [oldIntervention, newIntervention],
            if (toStatus != old.status) 'status': [old.status.wire, toStatus.wire],
            if (toMissing != old.missing) 'missing': [old.missing, toMissing],
          });
    });
  }
}
