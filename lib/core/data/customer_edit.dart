/// Correcting a customer: name, phone, WhatsApp flag, wilaya, commune.
///
/// Every order and device keeps its own copy of the customer
/// ([CustomerSnap]), and the device lists and the search read that copy. A
/// correction therefore rewrites, in ONE transaction with its `customer.update`
/// log line:
///   - `customers/{id}` (with its search tokens),
///   - the phone index `customerPhones/{phone}` when the phone changes,
///   - the copy inside every order and device of the customer (and the
///     devices' search tokens).
/// The copies keep their own `updatedAt`: a correction does not move a device
/// in the lists or restart its waiting time.
///
/// A phone must stay unique, so this needs a connection (plain transaction).
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/people.dart';
import 'contracts.dart';
import 'log_writer.dart';
import 'search_index.dart';

/// `logs.action` of a customer correction (also in firestore.rules).
const customerUpdateAction = 'customer.update';

abstract interface class CustomerEditor {
  /// Replaces the identity of [customerId] with [input].
  ///
  /// Throws [WorkflowError]: `invalidInput` (detail `name` | `phone` |
  /// `commune`), `notFound`, `phoneExists` (detail: the other customer's id).
  /// Does nothing when [input] changes nothing.
  Future<void> update({required Actor by, required String customerId, required CustomerInput input});
}

class FirestoreCustomerEditor implements CustomerEditor {
  FirestoreCustomerEditor(this._db);

  final FirebaseFirestore _db;

  /// Same shape as the `customerPhones/{phone}` rule.
  static final RegExp phoneShape = RegExp(r'^[0-9]{9,10}$');

  @override
  Future<void> update({required Actor by, required String customerId, required CustomerInput input}) {
    final name = input.name.trim();
    final phone = normalizePhone(input.phone);
    final commune = input.commune.trim();
    if (name.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'name');
    if (!phoneShape.hasMatch(phone)) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'phone');
    if (commune.isEmpty) throw const WorkflowError(WorkflowErrorCode.invalidInput, 'commune');

    final ref = _db.collection(Col.customers).doc(customerId);
    final phones = _db.collection(Col.customerPhones);

    return _db.runTransaction<void>((tx) async {
      // ---- reads ----------------------------------------------------------
      final snap = await tx.get(ref);
      if (!snap.exists) throw WorkflowError(WorkflowErrorCode.notFound, customerId);
      final before = Customer.fromMap(snap.id, snap.data()!);

      final changes = <String, dynamic>{
        if (before.name != name) 'name': [before.name, name],
        if (before.phone != phone) 'phone': [before.phone, phone],
        if (before.hasWhatsapp != input.hasWhatsapp) 'hasWhatsapp': [before.hasWhatsapp, input.hasWhatsapp],
        if (before.wilaya != input.wilaya) 'wilaya': [before.wilaya, input.wilaya],
        if (before.commune != commune) 'commune': [before.commune, commune],
      };
      if (changes.isEmpty) return;

      final phoneChanged = before.phone != phone;
      var newLinkExists = false;
      DocumentSnapshot<Map<String, dynamic>>? oldLink;
      if (phoneChanged) {
        final link = await tx.get(phones.doc(phone));
        if (link.exists) {
          final owner = link.data()?['customerId'] as String?;
          if (owner != customerId) throw WorkflowError(WorkflowErrorCode.phoneExists, owner);
          newLinkExists = true;
        }
        if (before.phone.isNotEmpty) oldLink = await tx.get(phones.doc(before.phone));
      }

      // Queried AFTER the transactional read of the customer: a new order
      // also writes the customer document, so one saved before that read is
      // in these results and one saved after it makes this transaction retry.
      final orders = await _db.collection(Col.receptions).where('customer.id', isEqualTo: customerId).get();
      final devices = await _db.collection(Col.tickets).where('customer.id', isEqualTo: customerId).get();

      // ---- writes ---------------------------------------------------------
      final copy = CustomerSnap(
        id: customerId,
        name: name,
        phone: phone,
        hasWhatsapp: input.hasWhatsapp,
        wilaya: input.wilaya,
        commune: commune,
      ).toMap();

      final logId = writeLog(tx, _db,
          by: by,
          action: customerUpdateAction,
          entity: LogEntity(type: 'customer', id: customerId, label: name),
          data: {'name': name, 'phone': phone, 'commune': commune},
          changes: changes);

      tx.update(ref, {
        'name': name,
        'phone': phone,
        'hasWhatsapp': input.hasWhatsapp,
        'wilaya': input.wilaya,
        'commune': commune,
        'search': customerTokens(name: name, phone: phone, commune: commune),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by.uid,
        'lastLogId': logId,
      });

      if (phoneChanged) {
        if (oldLink != null && oldLink.exists && oldLink.data()?['customerId'] == customerId) {
          tx.delete(oldLink.reference);
        }
        if (!newLinkExists) tx.set(phones.doc(phone), {'customerId': customerId});
      }

      for (final d in orders.docs) {
        if (_sameCopy(d.data()['customer'], copy)) continue;
        tx.update(d.reference, {'customer': copy});
      }
      for (final d in devices.docs) {
        final m = d.data();
        if (_sameCopy(m['customer'], copy)) continue;
        tx.update(d.reference, {
          'customer': copy,
          'search': ticketTokens(
            number: m['number'] as String? ?? '',
            receptionNumber: m['receptionNumber'] as String? ?? '',
            customerName: name,
            customerPhone: phone,
            productRef: m['productRef'] as String? ?? '',
          ),
        });
      }
    });
  }

  static bool _sameCopy(Object? current, Map<String, dynamic> copy) =>
      current is Map && current.length == copy.length && copy.entries.every((e) => current[e.key] == e.value);
}
