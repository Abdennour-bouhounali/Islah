/// Writes `logs/{id}` lines inside a Firestore transaction.
///
/// Every user action writes exactly one log line (sometimes two, e.g. a
/// reception that also registers a customer) in the same transaction as the
/// change it describes. The returned id is what the changed documents store in
/// `lastLogId`; security rules check that the log exists after the write and
/// that `by.uid` is the signed-in user.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import 'contracts.dart';

/// `entity` of a log line: what the action is about.
class LogEntity {
  const LogEntity({required this.type, required this.id, required this.label});

  /// 'reception' | 'customer' | 'ticket' | 'shipment' | 'return' | 'user'.
  final String type;
  final String id;

  /// Human label shown in the activity log: "R26-0052", "R26-0052-3", "B-1187"...
  final String label;

  Map<String, dynamic> toMap() => {'type': type, 'id': id, 'label': label};
}

/// A fresh `logs/{autoId}` reference. Use it when the log id must be known
/// before the log line itself can be written; pass it back as [writeLog]'s `ref`.
DocumentReference<Map<String, dynamic>> newLogRef(FirebaseFirestore db) => db.collection(Col.logs).doc();

/// Writes one log line in [tx] and returns its id.
///
/// [changes] maps a field to `[before, after]`, e.g. `{'status': ['ready', 'to_resend']}`.
/// Pass [ref] (from [newLogRef]) to use a pre-reserved id; otherwise a new auto id is used.
String writeLog(
  Transaction tx,
  FirebaseFirestore db, {
  required Actor by,
  required String action,
  required LogEntity entity,
  List<String> ticketIds = const [],
  Map<String, dynamic> data = const {},
  Map<String, dynamic> changes = const {},
  DocumentReference<Map<String, dynamic>>? ref,
}) {
  final doc = ref ?? newLogRef(db);
  tx.set(doc, {
    'at': FieldValue.serverTimestamp(),
    'by': by.toMap(),
    'action': action,
    'entity': entity.toMap(),
    'ticketIds': List<String>.of(ticketIds),
    'data': data,
    'changes': changes,
  });
  return doc.id;
}
