import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/data/search_index.dart' show normalizePhone;
import '../../core/models/people.dart';
import '../../core/widgets/phone_actions.dart' show latinDigits;

/// One product line of the form.
class LineState {
  const LineState({required this.id, this.ref = '', this.qty = 1, this.fault = '', this.photos = const []});

  /// Stable identity inside the form (survives removals of other lines).
  final int id;
  final String ref;
  final int qty;
  final String fault;
  /// Compressed photos of the device (WebP), in the order they were taken.
  final List<Uint8List> photos;

  bool get refOk => ref.trim().isNotEmpty;

  LineState copyWith({String? ref, int? qty, String? fault, List<Uint8List>? photos}) => LineState(
        id: id,
        ref: ref ?? this.ref,
        qty: qty ?? this.qty,
        fault: fault ?? this.fault,
        photos: photos ?? this.photos,
      );
}

enum ReceptionFormError { network, generic }

const int minQty = 1;
const int maxQty = 50;

class NewReceptionState {
  const NewReceptionState({
    this.customer,
    this.newCustomer = false,
    this.name = '',
    this.phone = '',
    this.hasWhatsapp = true,
    this.wilaya = 16,
    this.commune = '',
    this.lines = const [LineState(id: 0)],
    this.busy = false,
    this.showErrors = false,
    this.error,
    this.existsNotice = false,
  });

  final Customer? customer;
  final bool newCustomer;
  final String name;
  final String phone;
  final bool hasWhatsapp;
  final int wilaya;

  /// French commune name (the stored value).
  final String commune;
  final List<LineState> lines;
  final bool busy;

  /// Set after a first failed submit: invalid fields are highlighted.
  final bool showErrors;
  final ReceptionFormError? error;

  /// The customer was selected because the phone already existed.
  final bool existsNotice;

  String get phoneDigits => normalizePhone(phone);
  bool get nameOk => name.trim().isNotEmpty;
  bool get phoneOk => RegExp(r'^0\d{9}$').hasMatch(phoneDigits);
  bool get communeOk => commune.isNotEmpty;
  bool get customerChosen => customer != null || newCustomer;
  bool get customerOk => customer != null || (newCustomer && nameOk && phoneOk && communeOk);
  bool get linesOk => lines.every((l) => l.refOk);
  bool get valid => customerOk && linesOk;

  int get total => lines.fold(0, (s, l) => s + l.qty);

  NewReceptionState copyWith({
    Customer? customer,
    bool clearCustomer = false,
    bool? newCustomer,
    String? name,
    String? phone,
    bool? hasWhatsapp,
    int? wilaya,
    String? commune,
    List<LineState>? lines,
    bool? busy,
    bool? showErrors,
    ReceptionFormError? error,
    bool clearError = false,
    bool? existsNotice,
  }) =>
      NewReceptionState(
        customer: clearCustomer ? null : (customer ?? this.customer),
        newCustomer: newCustomer ?? this.newCustomer,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        hasWhatsapp: hasWhatsapp ?? this.hasWhatsapp,
        wilaya: wilaya ?? this.wilaya,
        commune: commune ?? this.commune,
        lines: lines ?? this.lines,
        busy: busy ?? this.busy,
        showErrors: showErrors ?? this.showErrors,
        error: clearError ? null : (error ?? this.error),
        existsNotice: existsNotice ?? this.existsNotice,
      );
}

final newReceptionProvider =
    NotifierProvider.autoDispose<NewReceptionController, NewReceptionState>(NewReceptionController.new);

class NewReceptionController extends Notifier<NewReceptionState> {
  int _nextId = 1;

  @override
  NewReceptionState build() => const NewReceptionState();

  // ------------------------------------------------------------ customer

  void selectCustomer(Customer c, {bool existsNotice = false}) {
    state = state.copyWith(customer: c, newCustomer: false, existsNotice: existsNotice, clearError: true);
  }

  void clearCustomer() {
    state = state.copyWith(clearCustomer: true, newCustomer: false, existsNotice: false);
  }

  /// Opens the new-customer fields, pre-filled from what was typed in the search box.
  void startNewCustomer(String query) {
    final q = query.trim();
    final digitsOnly = RegExp(r'^[\d\s]+$').hasMatch(q);
    state = state.copyWith(
      clearCustomer: true,
      newCustomer: true,
      existsNotice: false,
      name: RegExp(r'\d').hasMatch(q) ? '' : q,
      phone: digitsOnly ? q : '',
    );
  }

  void backToSearch() => state = state.copyWith(newCustomer: false);

  void setName(String v) => state = state.copyWith(name: v);
  void setPhone(String v) => state = state.copyWith(phone: latinDigits(v));
  void setWhatsapp(bool v) => state = state.copyWith(hasWhatsapp: v);
  void setWilaya(int w) => state = state.copyWith(wilaya: w, commune: '');
  void setCommune(String fr) => state = state.copyWith(commune: fr);

  // --------------------------------------------------------------- lines

  void _updateLine(int id, LineState Function(LineState) f) {
    state = state.copyWith(lines: [for (final l in state.lines) l.id == id ? f(l) : l]);
  }

  void addLine() => state = state.copyWith(lines: [...state.lines, LineState(id: _nextId++)]);

  void removeLine(int id) {
    if (state.lines.length < 2) return;
    state = state.copyWith(lines: [for (final l in state.lines) if (l.id != id) l]);
  }

  void setRef(int id, String v) => _updateLine(id, (l) => l.copyWith(ref: latinDigits(v).toUpperCase()));

  void changeQty(int id, int delta) =>
      _updateLine(id, (l) => l.copyWith(qty: (l.qty + delta).clamp(minQty, maxQty)));

  void setFault(int id, String v) => _updateLine(id, (l) => l.copyWith(fault: v));

  /// Appends a quick-pick fault to the description; returns the new text.
  String addFault(int id, String quick) {
    final line = state.lines.firstWhere((l) => l.id == id);
    final cur = line.fault.trim();
    final next = cur.isEmpty ? quick : '$cur · $quick';
    setFault(id, next);
    return next;
  }

  void addPhotos(int id, List<Uint8List> bytes) {
    if (bytes.isEmpty) return;
    _updateLine(id, (l) => l.copyWith(photos: [...l.photos, ...bytes]));
  }

  void removePhoto(int id, int index) => _updateLine(id, (l) {
        if (index < 0 || index >= l.photos.length) return l;
        return l.copyWith(photos: [...l.photos]..removeAt(index));
      });

  // -------------------------------------------------------------- submit

  /// Saves the reception. Returns its id, or null when validation or the write failed
  /// (the state then holds the reason; typed data is kept).
  Future<String?> submit() async {
    if (state.busy) return null;
    if (!state.valid) {
      state = state.copyWith(showErrors: true, clearError: true);
      return null;
    }
    final s = state;
    // Kept before the await: the write may finish after this notifier is disposed.
    final container = ref.container;
    state = s.copyWith(busy: true, clearError: true);
    try {
      final reception = await ref.read(receptionServiceProvider).create(
            by: ref.read(actorProvider),
            customerId: s.customer?.id,
            newCustomer: s.customer == null
                ? CustomerInput(
                    name: s.name.trim(),
                    phone: s.phoneDigits,
                    hasWhatsapp: s.hasWhatsapp,
                    wilaya: s.wilaya,
                    commune: s.commune,
                  )
                : null,
            lines: [
              for (final l in s.lines)
                ReceptionLineInput(
                  ref: l.ref.trim().toUpperCase(),
                  qty: l.qty,
                  fault: l.fault.trim().isEmpty ? null : l.fault.trim(),
                  photos: l.photos,
                ),
            ],
          );
      // The reception exists from here on: nothing below may turn this into a failure.
      container.invalidate(statusCountsProvider);
      if (ref.mounted) state = state.copyWith(busy: false);
      return reception.id;
    } on WorkflowError catch (e) {
      if (!ref.mounted) return null;
      if (e.code == WorkflowErrorCode.phoneExists && e.detail != null) {
        final c = await _loadCustomer(e.detail!);
        if (!ref.mounted) return null;
        if (c != null) {
          state = state.copyWith(busy: false, customer: c, newCustomer: false, existsNotice: true);
          return null;
        }
      }
      state = state.copyWith(busy: false, error: ReceptionFormError.generic);
    } on FirebaseException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        busy: false,
        error: e.code == 'unavailable' ? ReceptionFormError.network : ReceptionFormError.generic,
      );
    } catch (e, st) {
      debugPrint('$e\n$st');
      if (!ref.mounted) return null;
      state = state.copyWith(busy: false, error: ReceptionFormError.generic);
    }
    return null;
  }

  Future<Customer?> _loadCustomer(String id) async {
    try {
      final d = await ref.read(firestoreProvider).collection(Col.customers).doc(id).get();
      return d.exists ? Customer.fromMap(d.id, d.data()!) : null;
    } catch (e, st) {
      debugPrint('$e\n$st');
      return null;
    }
  }
}
