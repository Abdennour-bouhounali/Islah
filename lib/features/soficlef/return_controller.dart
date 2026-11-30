
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/models/soficlef_docs.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';

/// Validation problems shown under the form.
enum ReturnIssue { bons, agent, units }

/// Why a confirm failed.
enum ReturnFailure { stale, network, generic, duplicateBon }

/// What was chosen for one device. A device whose [verdict] is null is not part of this return.
class UnitChoice {
  const UnitChoice({this.verdict, this.intervention = defaultIntervention, this.resendBon});
  static const defaultIntervention = 'MECANISME';
  final Verdict? verdict;
  final String intervention;

  /// NO REPAR only: the new bon the device goes back to SOFICLEF on, right after
  /// the return is saved. Null = not resent now (it stays "not repaired").
  final String? resendBon;

  UnitChoice copyWith({Object? verdict = _keep, String? intervention, Object? resendBon = _keep}) {
    final v = identical(verdict, _keep) ? this.verdict : verdict as Verdict?;
    final bon = identical(resendBon, _keep) ? this.resendBon : resendBon as String?;
    return UnitChoice(
      verdict: v,
      intervention: intervention ?? this.intervention,
      // Only a NO REPAR device can be resent.
      resendBon: v == Verdict.noRepar ? bon : null,
    );
  }
}

const Object _keep = Object();

class ReturnState {
  const ReturnState({
    required this.step,
    required this.docNumber,
    required this.date,
    this.agent,
    this.bons = const {},
    this.scans = const [],
    this.units = const {},
    this.unmatched = const [],
    this.issue,
    this.failure,
    this.failedBon,
    this.busy = false,
  });

  final int step;
  final String docNumber;
  final DateTime date;

  /// The agent chosen or typed in the picker, or null while none is complete.
  final SoficlefAgent? agent;
  final Set<String> bons;
  /// Compressed photos of the paper documents (WebP), in the order taken.
  final List<Uint8List> scans;
  final Map<String, UnitChoice> units;
  final List<UnmatchedLine> unmatched;
  final ReturnIssue? issue;
  final ReturnFailure? failure;

  /// The resend bon behind [ReturnFailure.duplicateBon].
  final String? failedBon;
  final bool busy;

  UnitChoice choiceOf(String ticketId) => units[ticketId] ?? const UnitChoice();

  /// Something was entered, so leaving must be confirmed.
  bool get dirty =>
      docNumber.trim().isNotEmpty ||
      agent != null ||
      bons.isNotEmpty ||
      scans.isNotEmpty ||
      units.values.any((u) => u.verdict != null) ||
      unmatched.isNotEmpty;

  ReturnState copyWith({
    int? step,
    String? docNumber,
    DateTime? date,
    Object? agent = _keep,
    Set<String>? bons,
    List<Uint8List>? scans,
    Map<String, UnitChoice>? units,
    List<UnmatchedLine>? unmatched,
    Object? issue = _keep,
    Object? failure = _keep,
    Object? failedBon = _keep,
    bool? busy,
  }) =>
      ReturnState(
        step: step ?? this.step,
        docNumber: docNumber ?? this.docNumber,
        date: date ?? this.date,
        agent: identical(agent, _keep) ? this.agent : agent as SoficlefAgent?,
        bons: bons ?? this.bons,
        scans: scans ?? this.scans,
        units: units ?? this.units,
        unmatched: unmatched ?? this.unmatched,
        issue: identical(issue, _keep) ? this.issue : issue as ReturnIssue?,
        failure: identical(failure, _keep) ? this.failure : failure as ReturnFailure?,
        failedBon: identical(failedBon, _keep) ? this.failedBon : failedBon as String?,
        busy: busy ?? this.busy,
      );
}

/// Outcome of a successful confirm, for the snackbar. [resendFailedBon] is set
/// when the return was saved but sending a NO REPAR device again failed.
typedef ReturnResult = ({ReturnDoc doc, int received, int missing, int resent, String? resendFailedBon});

/// Wizard state. The family argument is the bon pre-selected in step 1.
final returnControllerProvider =
    NotifierProvider.autoDispose.family<ReturnController, ReturnState, String?>(ReturnController.new);

class ReturnController extends Notifier<ReturnState> {
  ReturnController(this.initialBon);
  final String? initialBon;

  @override
  ReturnState build() {
    final now = DateTime.now();
    return ReturnState(
      step: 1,
      docNumber: '',
      date: DateTime(now.year, now.month, now.day),
      bons: initialBon == null ? const {} : {initialBon!},
    );
  }

  void setDocNumber(String v) => state = state.copyWith(docNumber: v);

  void setDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    state = state.copyWith(date: day.isAfter(today) ? today : day);
  }

  /// The picker's choice: a known agent, a complete new one (empty id), or null.
  void setAgent(SoficlefAgent? a) =>
      state = state.copyWith(agent: a, issue: state.issue == ReturnIssue.agent ? null : state.issue);

  void toggleBon(String bon) {
    final s = {...state.bons};
    if (!s.remove(bon)) s.add(bon);
    state = state.copyWith(bons: s, issue: null);
  }

  void addScans(List<Uint8List> bytes) {
    if (bytes.isNotEmpty) state = state.copyWith(scans: [...state.scans, ...bytes]);
  }

  void removeScan(int index) {
    if (index < 0 || index >= state.scans.length) return;
    state = state.copyWith(scans: [...state.scans]..removeAt(index));
  }

  void setVerdict(String ticketId, Verdict? v) {
    final cur = state.choiceOf(ticketId);
    // Tapping the chosen verdict again clears it.
    final next = cur.verdict == v ? null : v;
    state = state.copyWith(units: {...state.units, ticketId: cur.copyWith(verdict: next)}, issue: null);
  }

  void setIntervention(String ticketId, String iv) {
    final cur = state.choiceOf(ticketId);
    state = state.copyWith(units: {...state.units, ticketId: cur.copyWith(intervention: iv)});
  }

  /// One verdict for every device of a reference group.
  void applyToGroup(Iterable<String> ticketIds, Verdict v) {
    final m = {...state.units};
    for (final id in ticketIds) {
      m[id] = state.choiceOf(id).copyWith(verdict: v);
    }
    state = state.copyWith(units: m, issue: null);
  }

  void setGroupIntervention(Iterable<String> ticketIds, String iv) {
    final m = {...state.units};
    for (final id in ticketIds) {
      m[id] = state.choiceOf(id).copyWith(intervention: iv);
    }
    state = state.copyWith(units: m);
  }

  void allRepar(Iterable<String> ticketIds) => applyToGroup(ticketIds, Verdict.repar);

  /// Sends these NO REPAR devices back on [bon] after the return (null = not now).
  void setResendBon(Iterable<String> ticketIds, String? bon) {
    final m = {...state.units};
    for (final id in ticketIds) {
      m[id] = state.choiceOf(id).copyWith(resendBon: bon);
    }
    state = state.copyWith(units: m, failure: null, failedBon: null);
  }

  /// Devices to send again, by new bon number, in first-seen order.
  Map<String, List<String>> resendPlan(List<ReturnUnit> units) {
    final plan = <String, List<String>>{};
    for (final u in units) {
      if (u.verdict != Verdict.noRepar) continue;
      final bon = state.choiceOf(u.ticketId).resendBon;
      if (bon != null) (plan[bon] ??= []).add(u.ticketId);
    }
    return plan;
  }

  Future<bool> _bonExists(String bon) async {
    final sub = ref.listen(shipmentProvider(bon), (_, _) {});
    try {
      return await ref.read(shipmentProvider(bon).future) != null;
    } finally {
      sub.close();
    }
  }

  void addUnmatched(UnmatchedLine l) =>
      state = state.copyWith(unmatched: [...state.unmatched, l], issue: null);

  void removeUnmatched(int i) {
    final l = [...state.unmatched]..removeAt(i);
    state = state.copyWith(unmatched: l);
  }

  void prev() {
    if (state.step > 1) state = state.copyWith(step: state.step - 1, issue: null, failure: null);
  }

  /// Validates the current step and moves on. [tickets] are the devices of step 2.
  void next(List<Ticket> tickets) {
    if (state.step == 1) {
      if (state.bons.isEmpty) {
        state = state.copyWith(issue: ReturnIssue.bons);
      } else if (state.agent == null) {
        state = state.copyWith(issue: ReturnIssue.agent);
      } else {
        state = state.copyWith(step: 2, issue: null);
      }
    } else if (state.step == 2) {
      if (selectedUnits(tickets).isEmpty && state.unmatched.isEmpty) {
        state = state.copyWith(issue: ReturnIssue.units);
      } else {
        state = state.copyWith(step: 3, issue: null);
      }
    }
  }

  /// Units that will be sent: a verdict was chosen and the ticket is still listed.
  List<ReturnUnit> selectedUnits(List<Ticket> tickets) => [
        for (final t in tickets)
          if (state.choiceOf(t.id).verdict case final v?)
            ReturnUnit(
              ticketId: t.id,
              bonNumber: t.currentBon ?? '',
              ref: t.productRef,
              verdict: v,
              intervention: v == Verdict.noLivre ? null : state.choiceOf(t.id).intervention,
            ),
      ];

  /// Sends the return. Returns null on failure (state keeps everything entered).
  Future<ReturnResult?> submit(List<Ticket> tickets) async {
    final s = state;
    final agent = s.agent;
    if (s.busy) return null;
    final units = selectedUnits(tickets);
    if (agent == null || s.bons.isEmpty || (units.isEmpty && s.unmatched.isEmpty)) return null;
    state = s.copyWith(busy: true, failure: null, failedBon: null);
    final plan = resendPlan(units);
    final ReturnDoc doc;
    try {
      // A resend bon that already exists would fail after the return is saved: check first.
      for (final bon in plan.keys) {
        if (await _bonExists(bon)) {
          if (ref.mounted) state = state.copyWith(busy: false, failure: ReturnFailure.duplicateBon, failedBon: bon);
          return null;
        }
      }
      doc = await ref.read(returnServiceProvider).create(
            by: ref.read(actorProvider),
            docNumber: s.docNumber.trim(),
            date: s.date,
            agent: agent,
            bonNumbers: s.bons.toList()..sort(),
            units: units,
            unmatched: s.unmatched,
            scans: s.scans,
          );
    } on WorkflowError catch (e, st) {
      debugPrint('return failed: $e\n$st');
      final stale = e.code == WorkflowErrorCode.stale;
      _fail(
        stale ? ReturnFailure.stale : ReturnFailure.generic,
        step: stale ? 2 : s.step,
      );
      return null;
    } on FirebaseException catch (e, st) {
      debugPrint('return failed: ${e.code} $e\n$st');
      final net = e.code == 'unavailable' || e.code == 'network-request-failed';
      _fail(net ? ReturnFailure.network : ReturnFailure.generic);
      return null;
    } catch (e, st) {
      debugPrint('return failed: $e\n$st');
      _fail(ReturnFailure.generic);
      return null;
    }
    // The return is saved. NO REPAR devices chosen for a resend now go
    // not_repaired -> to_resend -> at_soficlef on their new bon, with the
    // return's agent and date (the same steps as "Resend" + "Send to SOFICLEF").
    var resent = 0;
    String? resendFailedBon;
    for (final MapEntry(key: bon, value: ids) in plan.entries) {
      try {
        final by = ref.read(actorProvider);
        for (final id in ids) {
          await ref.read(ticketWorkflowProvider).resend(by: by, ticketId: id, reason: Verdict.noRepar.code);
        }
        await ref.read(shipmentServiceProvider).create(
              by: by,
              bonNumber: bon,
              date: s.date,
              agent: doc.agent,
              ticketIds: ids,
            );
        resent += ids.length;
      } catch (e, st) {
        debugPrint('resend on $bon failed: $e\n$st');
        resendFailedBon ??= bon;
      }
    }
    final missing = units.where((u) => u.verdict == Verdict.noLivre).length;
    final result = (
      doc: doc,
      received: units.length - missing,
      missing: missing,
      resent: resent,
      resendFailedBon: resendFailedBon,
    );
    // The notifier may be gone if the screen was closed meanwhile.
    if (ref.mounted) {
      ref.invalidate(statusCountsProvider);
      state = state.copyWith(busy: false);
    }
    return result;
  }

  void _fail(ReturnFailure failure, {int? step}) {
    if (!ref.mounted) return;
    state = state.copyWith(busy: false, failure: failure, step: step);
  }
}
