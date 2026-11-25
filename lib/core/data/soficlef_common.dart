/// Shared pieces of the SOFICLEF shipment and return services: the agent
/// directory (`soficlefAgents`), the scan photo, and transaction limits.
library;

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import 'contracts.dart';

/// Firestore limit on writes in one transaction.
const int maxWritesPerTransaction = 500;

/// Largest scan accepted, matching the `photos` security rule (300 KiB).
const int maxScanBytes = 307200;

String? cleanText(String? s) {
  final v = s?.trim();
  return (v == null || v.isEmpty) ? null : v;
}

/// True when [id] can be used verbatim as a Firestore document id.
bool isValidDocId(String id) =>
    id.isNotEmpty &&
    !id.contains('/') &&
    id != '.' &&
    id != '..' &&
    !(id.startsWith('__') && id.endsWith('__')) &&
    id.length <= 1500;

/// Agent typed or picked in the form, with trimmed fields. Throws
/// `invalidInput('agent')` when it is a new agent without a name.
SoficlefAgent cleanAgent(SoficlefAgent a) {
  final c = SoficlefAgent(
    id: a.id.trim(),
    firstName: a.firstName.trim(),
    lastName: a.lastName.trim(),
    phone: a.phone.trim(),
  );
  if (c.id.isEmpty && c.fullName.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'agent');
  if (c.id.isNotEmpty && !isValidDocId(c.id)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'agent');
  return c;
}

/// Throws `invalidInput('scan')` if the scan is empty or larger than the rule allows.
void checkScan(Uint8List? scan) {
  if (scan == null) return;
  if (scan.isEmpty || scan.lengthInBytes > maxScanBytes) {
    throw const WorkflowError(WorkflowErrorCode.invalidInput, 'scan');
  }
}

/// The agent's `soficlefAgents` document, read inside the transaction so the
/// write can be an `update` (existing) or a `set` (new / unknown id).
class AgentTx {
  AgentTx._(this.ref, this.snap, this.agent);

  final DocumentReference<Map<String, dynamic>> ref;
  final DocumentSnapshot<Map<String, dynamic>>? snap;

  /// The agent with its final id, as embedded in shipments and returns.
  final SoficlefAgent agent;

  /// Reads (existing id) or reserves (empty id) the agent document.
  static Future<AgentTx> read(Transaction tx, FirebaseFirestore db, SoficlefAgent cleaned) async {
    final col = db.collection(Col.soficlefAgents);
    if (cleaned.id.isEmpty) {
      final ref = col.doc();
      return AgentTx._(
        ref,
        null,
        SoficlefAgent(id: ref.id, firstName: cleaned.firstName, lastName: cleaned.lastName, phone: cleaned.phone),
      );
    }
    final ref = col.doc(cleaned.id);
    return AgentTx._(ref, await tx.get(ref), cleaned);
  }

  /// Creates the agent or bumps its `lastSeenAt` (the agent list is ordered by it).
  void write(Transaction tx, Actor by) {
    if (snap?.exists ?? false) {
      tx.update(ref, {'lastSeenAt': FieldValue.serverTimestamp()});
    } else {
      tx.set(ref, {
        'firstName': agent.firstName,
        'lastName': agent.lastName,
        'phone': agent.phone,
        'lastSeenAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': by.uid,
      });
    }
  }
}

/// `photos/{id}` document for a paper scan (at most 8 fields, never updated).
Map<String, dynamic> scanPhotoData(
  Uint8List bytes, {
  required String kind,
  required Actor by,
  Map<String, Object?> extra = const {},
}) => {'bytes': Blob(bytes), 'kind': kind, ...extra, 'createdAt': FieldValue.serverTimestamp(), 'createdBy': by.uid};
