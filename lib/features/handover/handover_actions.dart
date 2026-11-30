import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/contracts.dart';
import '../../core/data/handover_contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/ticket.dart';
import '../../core/widgets/phone_actions.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/check_sheets.dart';
import 'handover_sheets.dart';

/// Opens a link outside the app (WhatsApp). A provider so tests can replace it.
final externalLauncherProvider = Provider<Future<bool> Function(Uri uri)>((ref) => launchExternal);

/// Runs one logged write and says how it went in a snackbar: [okMessage]
/// (default "saved"), "kept on the phone" when it was queued offline, or the
/// error. Returns true when the write was accepted.
///
/// [onBusy] is called with true just before the write and false after it, so
/// a page can disable its buttons for that time only (not while a sheet is open).
Future<bool> runLoggedWrite(
  BuildContext context,
  Future<void> Function() write, {
  String? okMessage,
  ValueChanged<bool>? onBusy,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // The container outlives the page: the write may finish after the user left.
  final container = ProviderScope.containerOf(context, listen: false);
  var ok = false;
  String message;
  onBusy?.call(true);
  try {
    await write();
    // The write succeeded: nothing below may report a failure.
    ok = true;
    var online = true;
    try {
      online = container.read(onlineProvider).value ?? true;
      container.invalidate(statusCountsProvider);
    } catch (e, st) {
      debugPrint('$e\n$st');
    }
    message = online ? (okMessage ?? l.okSaved) : l.offSaved;
  } on WorkflowError catch (e, st) {
    debugPrint('$e\n$st');
    message = e.code == WorkflowErrorCode.stale ? l.errStale : l.errGeneric;
  } on FirebaseException catch (e, st) {
    debugPrint('$e\n$st');
    message = e.code == 'unavailable' ? l.errNetwork : l.errGeneric;
  } catch (e, st) {
    debugPrint('$e\n$st');
    message = l.errGeneric;
  } finally {
    onBusy?.call(false);
  }
  messenger.showSnackBar(SnackBar(content: Text(message)));
  return ok;
}

/// Shows the message for [tickets] (devices of one customer waiting for
/// handover), opens WhatsApp when that is the channel, and records the
/// notification. Nothing is recorded if WhatsApp could not be opened.
Future<bool> notifyCustomer(BuildContext context, List<Ticket> tickets, {ValueChanged<bool>? onBusy}) async {
  if (tickets.isEmpty) return false;
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final message = notifyMessage(l, tickets);
  final via = await showNotifySheet(context, tickets);
  if (via == null || !context.mounted) return false;
  if (via == NotifyVia.whatsapp) {
    final opened = await container.read(externalLauncherProvider)(
      whatsappUri(tickets.first.customer.phone, text: message),
    );
    if (!opened) {
      messenger.showSnackBar(SnackBar(content: Text(l.errGeneric)));
      return false;
    }
    if (!context.mounted) return false;
  }
  final service = container.read(handoverServiceProvider);
  final by = container.read(actorProvider);
  return runLoggedWrite(
    context,
    () => service.notify(by: by, ticketIds: [for (final t in tickets) t.id], via: via),
    onBusy: onBusy,
  );
}

/// Asks which of [tickets] leave, how and with whom, then delivers them.
Future<bool> deliverTickets(BuildContext context, List<Ticket> tickets, {ValueChanged<bool>? onBusy}) async {
  if (tickets.isEmpty) return false;
  final l = AppLocalizations.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final choice = await showDeliverSheet(context, tickets);
  if (choice == null || !context.mounted) return false;
  final service = container.read(handoverServiceProvider);
  final by = container.read(actorProvider);
  return runLoggedWrite(
    context,
    () => service.deliver(
      by: by,
      ticketIds: choice.ticketIds,
      mode: choice.mode,
      to: choice.to,
      note: choice.note,
    ),
    okMessage: l.delOk(choice.ticketIds.length),
    onBusy: onBusy,
  );
}

/// The customer brought a delivered device back: asks why, reopens the file.
Future<bool> reopenTicket(BuildContext context, Ticket ticket, {ValueChanged<bool>? onBusy}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final reason = await showReopenSheet(context);
  if (reason == null || !context.mounted) return false;
  final service = container.read(handoverServiceProvider);
  final by = container.read(actorProvider);
  return runLoggedWrite(
    context,
    () => service.reopen(by: by, ticketId: ticket.id, reason: reason),
    onBusy: onBusy,
  );
}
