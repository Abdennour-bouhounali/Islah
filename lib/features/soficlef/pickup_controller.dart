
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import 'widgets/bon_card.dart';
import 'widgets/input_formatters.dart' show bonNumberPattern;

/// Statuses a device can be sent from.
final pickupStatusesKey = statusesKey(const [TicketStatus.received, TicketStatus.toResend]);

enum PickupError { none, bon, duplicate, agent, stale, network, generic, futureDate }

enum PickupOutcome { success, duplicate, stale, network, generic }

class PickupState {
  const PickupState({
    this.step = 1,
    this.tickets = const [],
    this.selected = const {},
    this.bon = '',
    required this.date,
    this.agent,
    this.photo,
    this.error = PickupError.none,
    this.submitting = false,
    this.done = false,
    this.created,
  });

  final int step; // 1..3
  final List<Ticket> tickets; // everything waiting to be sent
  final Set<String> selected;
  final String bon;
  final DateTime date;
  final SoficlefAgent? agent;
  final Uint8List? photo;
  final PickupError error;
  final bool submitting;
  final bool done;
  final String? created; // bon number once created

  List<Ticket> get selectedTickets => [for (final t in tickets) if (selected.contains(t.id)) t];

  /// The paper bon lines computed from the selection, in first-seen order.
  List<BonLine> get lines => bonLinesFromRefs(selectedTickets.map((t) => t.productRef));

  /// True once the user typed something that would be lost on leaving.
  bool get hasEnteredData => bon.trim().isNotEmpty || agent != null || photo != null;

  PickupState copyWith({
    int? step,
    List<Ticket>? tickets,
    Set<String>? selected,
    String? bon,
    DateTime? date,
    Object? agent = _keep,
    Object? photo = _keep,
    PickupError? error,
    bool? submitting,
    bool? done,
    String? created,
  }) =>
      PickupState(
        step: step ?? this.step,
        tickets: tickets ?? this.tickets,
        selected: selected ?? this.selected,
        bon: bon ?? this.bon,
        date: date ?? this.date,
        agent: identical(agent, _keep) ? this.agent : agent as SoficlefAgent?,
        photo: identical(photo, _keep) ? this.photo : photo as Uint8List?,
        error: error ?? this.error,
        submitting: submitting ?? this.submitting,
        done: done ?? this.done,
        created: created ?? this.created,
      );
}

const Object _keep = Object();

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

final pickupControllerProvider =
    NotifierProvider.autoDispose<PickupController, PickupState>(PickupController.new);

class PickupController extends Notifier<PickupState> {
  final Set<String> _seen = {};

  @override
  PickupState build() => PickupState(date: dateOnly(DateTime.now()));

  /// Called with every snapshot of the waiting devices. New devices are selected
  /// (the first snapshot selects them all); devices that left are dropped.
  void syncTickets(List<Ticket> tickets) {
    final ids = {for (final t in tickets) t.id};
    final sel = {for (final id in state.selected) if (ids.contains(id)) id};
    for (final id in ids) {
      if (_seen.add(id)) sel.add(id);
    }
    state = state.copyWith(tickets: tickets, selected: sel);
  }

  void toggle(String id) {
    final sel = {...state.selected};
    if (!sel.remove(id)) sel.add(id);
    state = state.copyWith(selected: sel);
  }

  /// Toggle a whole group: all selected -> none, otherwise all.
  void toggleGroup(Iterable<String> ids) {
    final list = ids.toList();
    final sel = {...state.selected};
    if (list.every(sel.contains)) {
      sel.removeAll(list);
    } else {
      sel.addAll(list);
    }
    state = state.copyWith(selected: sel);
  }

  void toggleAll() {
    final all = {for (final t in state.tickets) t.id};
    state = state.copyWith(selected: state.selected.length == all.length ? <String>{} : all);
  }

  void setBon(String v) => state = state.copyWith(bon: v, error: state.error == PickupError.bon || state.error == PickupError.duplicate ? PickupError.none : null);
  void setDate(DateTime d) => state = state.copyWith(date: dateOnly(d), error: PickupError.none);
  void setAgent(SoficlefAgent? a) =>
      state = state.copyWith(agent: a, error: state.error == PickupError.agent ? PickupError.none : null);
  void setPhoto(Uint8List? p) => state = state.copyWith(photo: p);

  void prev() {
    if (state.step > 1) state = state.copyWith(step: state.step - 1, error: PickupError.none);
  }

  /// Moves forward; returns false (and sets [PickupState.error]) when the step is not valid.
  bool next() {
    if (state.step == 1) {
      if (state.selected.isEmpty) return false;
      state = state.copyWith(step: 2, error: PickupError.none);
      return true;
    }
    if (state.step == 2) {
      final bon = state.bon.trim();
      if (!bonNumberPattern.hasMatch(bon)) {
        state = state.copyWith(error: PickupError.bon);
        return false;
      }
      if (state.agent == null) {
        state = state.copyWith(error: PickupError.agent);
        return false;
      }
      if (state.date.isAfter(dateOnly(DateTime.now()))) {
        state = state.copyWith(error: PickupError.futureDate);
        return false;
      }
      state = state.copyWith(step: 3, error: PickupError.none);
      return true;
    }
    return false;
  }

  Future<PickupOutcome> submit() async {
    if (state.submitting) return PickupOutcome.generic;
    final s = state;
    state = s.copyWith(submitting: true, error: PickupError.none);
    try {
      final bon = s.bon.trim();
      await ref.read(shipmentServiceProvider).create(
            by: ref.read(actorProvider),
            bonNumber: bon,
            date: s.date,
            agent: s.agent!,
            ticketIds: [for (final t in s.selectedTickets) t.id],
            scan: s.photo,
          );
      // The write succeeded. The notifier may be gone if the screen was closed meanwhile.
      if (ref.mounted) {
        ref.invalidate(statusCountsProvider);
        state = state.copyWith(submitting: false, done: true, created: bon);
      }
      return PickupOutcome.success;
    } on WorkflowError catch (e, st) {
      debugPrint('pickup failed: $e\n$st');
      switch (e.code) {
        case WorkflowErrorCode.duplicateBon:
          _fail(PickupError.duplicate, step: 2);
          return PickupOutcome.duplicate;
        case WorkflowErrorCode.stale:
          _fail(PickupError.stale);
          return PickupOutcome.stale;
        default:
          _fail(PickupError.generic);
          return PickupOutcome.generic;
      }
    } on FirebaseException catch (e, st) {
      debugPrint('pickup failed: ${e.code} $e\n$st');
      final net = e.code == 'unavailable' || e.code == 'network-request-failed';
      _fail(net ? PickupError.network : PickupError.generic);
      return net ? PickupOutcome.network : PickupOutcome.generic;
    } catch (e, st) {
      debugPrint('pickup failed: $e\n$st');
      _fail(PickupError.generic);
      return PickupOutcome.generic;
    }
  }

  void _fail(PickupError error, {int? step}) {
    if (!ref.mounted) return;
    state = state.copyWith(submitting: false, error: error, step: step);
  }
}
