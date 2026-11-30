/// Write-side contract of the handover (phase 2): tell the customer, hand the
/// devices over, reopen a file the customer brought back.
///
/// Same rules as `contracts.dart`: one action = the change and its `logs` line
/// written together, status only through the transition table, reception
/// counters kept in sync. These three also work offline (see `offline_write.dart`).
library;

import '../models/people.dart';

/// How the customer was told (`tickets.notifiedVia`).
enum NotifyVia {
  whatsapp('whatsapp'),
  phone('phone');

  const NotifyVia(this.wire);
  final String wire;
}

/// How the devices left the shop (`tickets.delivery.mode`).
enum DeliveryMode {
  pickup('pickup'),
  shipped('shipped');

  const DeliveryMode(this.wire);
  final String wire;
}

abstract interface class HandoverService {
  /// Records that the customer was told about [ticketIds] (one message for the
  /// lot): sets `notifiedAt` / `notifiedVia`, status unchanged. Every ticket
  /// must be waiting for handover (ready, exchange, not_repaired, hg, avoir),
  /// else [WorkflowError.stale]. One log line `ticket.notify`.
  Future<void> notify({required Actor by, required List<String> ticketIds, required NotifyVia via});

  /// Hands [ticketIds] to the customer: status -> `delivered`, `outcome` = the
  /// status it had, `delivery = {at, mode, to, note, by}`. Every ticket must be
  /// waiting for handover, else [WorkflowError.stale]. One log line
  /// `ticket.deliver` for the lot. [to] must not be blank.
  Future<void> deliver({
    required Actor by,
    required List<String> ticketIds,
    required DeliveryMode mode,
    required String to,
    String? note,
  });

  /// The customer brought a delivered device back: `delivered` -> `to_resend`,
  /// same file, history kept. [reason] is required. Log line `ticket.reopen`.
  Future<void> reopen({required Actor by, required String ticketId, required String reason});
}
