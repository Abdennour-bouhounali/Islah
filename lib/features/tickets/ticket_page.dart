import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart' show tsToDate;
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import '../admin/admin_edit_sheets.dart';
import '../admin/hard_delete.dart';
import '../handover/handover_actions.dart';
import 'widgets/check_sheets.dart';
import 'widgets/customer_card.dart';
import 'widgets/cycle_card.dart';
import 'widgets/retry_view.dart';
import 'widgets/ticket_row.dart' show agoText;
import 'widgets/ticket_timeline.dart';

/// The device file: status banner, device, customer, cycles, history and the
/// action that fits the current status.
class TicketPage extends ConsumerWidget {
  const TicketPage({super.key, required this.ticketId});

  final String ticketId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(ticketProvider(ticketId));
    return async.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, st) {
        debugPrint('$e\n$st');
        return Scaffold(
          appBar: AppBar(),
          body: KeyedSubtree(
            key: const Key('ticket-error'),
            child: RetryView(
              onRetry: () => ref.invalidate(ticketProvider(ticketId)),
            ),
          ),
        );
      },
      data: (ticket) {
        if (ticket == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(key: const Key('ticket-missing'), child: Text(l.none)),
          );
        }
        return _TicketView(ticket: ticket);
      },
    );
  }
}

class _TicketView extends ConsumerStatefulWidget {
  const _TicketView({required this.ticket});
  final Ticket ticket;

  @override
  ConsumerState<_TicketView> createState() => _TicketViewState();
}

class _TicketViewState extends ConsumerState<_TicketView> {
  bool _busy = false;

  /// Busy only while a write is in flight (not while a sheet is open).
  void _setBusy(bool busy) {
    if (mounted) setState(() => _busy = busy);
  }

  /// One write at a time; the snackbar says how it went.
  Future<void> _workflow(Future<void> Function(TicketWorkflow wf) action) async {
    if (_busy) return;
    final wf = ref.read(ticketWorkflowProvider);
    await runLoggedWrite(context, () => action(wf), onBusy: _setBusy);
  }

  Future<void> _notify() async {
    if (_busy) return;
    await notifyCustomer(context, [widget.ticket], onBusy: _setBusy);
  }

  Future<void> _deliver() async {
    if (_busy) return;
    await deliverTickets(context, [widget.ticket], onBusy: _setBusy);
  }

  /// Admin: delete the whole device file, then leave the page.
  Future<void> _hardDelete() async {
    if (_busy) return;
    final t = widget.ticket;
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    final gone = await confirmHardDelete(
      context,
      AppLocalizations.of(context).hdTicket(t.number),
      (service, by) => service.ticket(by: by, ticketId: t.id),
    );
    if (!gone || !mounted) return;
    if (router != null && router.canPop()) {
      router.pop();
    } else if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _reopen() async {
    if (_busy) return;
    await reopenTicket(context, widget.ticket, onBusy: _setBusy);
  }

  Future<void> _cancel() async {
    final reason = await showCancelSheet(context);
    if (reason == null || !mounted) return;
    final by = ref.read(actorProvider);
    await _workflow((wf) => wf.cancel(by: by, ticketId: widget.ticket.id, reason: reason));
  }

  Future<void> _ko() async {
    final note = await showKoSheet(context);
    if (note == null || !mounted) return;
    final by = ref.read(actorProvider);
    await _workflow(
      (wf) => wf.check(by: by, ticketId: widget.ticket.id, ok: false, note: note.isEmpty ? null : note),
    );
  }

  Future<void> _ok() {
    final by = ref.read(actorProvider);
    return _workflow((wf) => wf.check(by: by, ticketId: widget.ticket.id, ok: true));
  }

  Future<void> _resend() async {
    final reason = await showResendSheet(context);
    if (reason == null || !mounted) return;
    final by = ref.read(actorProvider);
    await _workflow(
      (wf) => wf.resend(by: by, ticketId: widget.ticket.id, reason: reason.isEmpty ? null : reason),
    );
  }

  Widget? _actions(AppLocalizations l) {
    final t = widget.ticket;
    switch (t.status) {
      case TicketStatus.received:
        return _single(
          key: 'act-cancel',
          label: l.aCancel,
          onPressed: _cancel,
          danger: true,
        );
      case TicketStatus.ready:
        if (t.shopCheck == 'ok') return _notifyAndDeliver(l.aDeliver);
        return Row(
          children: [
            Expanded(
              child: _Btn(
                key: const Key('act-check-ko'),
                label: l.chkKo,
                busy: _busy,
                onPressed: _ko,
                style: _Style.danger,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Btn(
                key: const Key('act-check-ok'),
                label: l.chkOk,
                busy: _busy,
                onPressed: _ok,
                style: _Style.ok,
              ),
            ),
          ],
        );
      case TicketStatus.exchange:
        return _notifyAndDeliver(l.aDeliver);
      case TicketStatus.avoir:
        return _notifyAndDeliver(l.aGiveback);
      case TicketStatus.notRepaired:
      case TicketStatus.hg:
        return _pair(
          _Btn(
            key: const Key('act-resend'),
            label: t.status == TicketStatus.hg ? l.aResendPaid : l.aResend,
            busy: _busy,
            onPressed: _resend,
            style: _Style.outline,
          ),
          _deliverBtn(l.aGiveback),
        );
      case TicketStatus.delivered:
        return _single(key: 'act-reopen', label: l.aReopen, onPressed: _reopen, danger: true);
      default:
        return null;
    }
  }

  Widget _pair(Widget start, Widget end) => Row(
    children: [
      Expanded(child: start),
      const SizedBox(width: 8),
      Expanded(child: end),
    ],
  );

  Widget _deliverBtn(String label) => _Btn(
    key: const Key('act-deliver'),
    label: label,
    icon: Icons.back_hand_outlined,
    busy: _busy,
    onPressed: _deliver,
    style: _Style.primary,
  );

  Widget _notifyAndDeliver(String deliverLabel) => _pair(
    _Btn(
      key: const Key('act-notify'),
      label: AppLocalizations.of(context).aNotify,
      icon: Icons.chat_bubble_outline,
      busy: _busy,
      onPressed: _notify,
      style: _Style.outline,
    ),
    _deliverBtn(deliverLabel),
  );

  Widget _single({
    required String key,
    required String label,
    required VoidCallback onPressed,
    bool danger = false,
  }) => _Btn(
    key: Key(key),
    label: label,
    busy: _busy,
    onPressed: onPressed,
    style: danger ? _Style.danger : _Style.outline,
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = widget.ticket;
    final actions = _actions(l);
    final logs = ref.watch(ticketLogsProvider(t.id));
    final cycles = t.cycles.reversed.toList();

    return PopScope(
      // No leaving while a write is in flight.
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: RefText(t.number),
          actions: [
            if (isAdminOf(ref)) ...[
              AdminEditButton(
                key: const Key('ticket-edit-device'),
                tooltip: l.aeDevice,
                onPressed: () => showDeviceInfoSheet(context, t),
              ),
              AdminEditButton(
                key: const Key('ticket-edit-status'),
                tooltip: l.aeStatus,
                icon: Icons.swap_horiz,
                onPressed: () => showDeviceStatusSheet(context, t),
              ),
              HardDeleteButton(key: const Key('ticket-hard-delete'), onPressed: _hardDelete),
            ],
          ],
        ),
        bottomNavigationBar: actions == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
                  child: actions,
                ),
              ),
        body: ListView(
          padding: const EdgeInsetsDirectional.all(16),
          children: [
            _Banner(ticket: t),
            _ReceptionLink(ticket: t),
            _DeviceCard(ticket: t),
            CustomerCard.snap(
              t.customer,
              // Devices waiting for the customer: WhatsApp sends the "come and get it" message.
              onWhatsapp: t.status.isHandover ? _notify : null,
            ),
            _Section(l.secCycles),
            if (cycles.isEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
                child: Text(
                  l.noCycles,
                  key: const Key('no-cycles'),
                  style: TextStyle(color: context.colors.muted),
                ),
              )
            else
              for (final c in cycles) ...[
                CycleCard(key: Key('cycle-${c.n}'), cycle: c),
                // The admin corrects the verdict of a trip a return document answered.
                if (c.returnId != null && isAdminOf(ref))
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      key: Key('cycle-verdict-${c.n}'),
                      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                      onPressed: () => showVerdictSheet(context, t, c),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(l.aeVerdict),
                    ),
                  ),
              ],
            _Section(l.secHist),
            logs.when(
              loading: () => const Padding(
                padding: EdgeInsetsDirectional.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Text(l.errGeneric),
              data: (list) => TicketTimeline(logs: list, ticket: t),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Style { outline, danger, ok, primary }

/// A 48+ px action button, busy while its action runs.
class _Btn extends StatelessWidget {
  const _Btn({
    super.key,
    required this.label,
    required this.onPressed,
    required this.busy,
    required this.style,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final bool busy;
  final _Style style;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final color = switch (style) {
      _Style.danger => theme.colorScheme.error,
      _Style.ok => c.status(DisplayStatus.delivered).fg,
      _Style.outline => c.primary,
      _Style.primary => c.action,
    };
    final filled = style == _Style.ok || style == _Style.primary;
    final child = busy
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: filled ? Colors.white : color),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: filled
          ? FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
              ),
              onPressed: busy ? null : onPressed,
              child: child,
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color),
              ),
              onPressed: busy ? null : onPressed,
              child: child,
            ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 14, bottom: 8, start: 2),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: context.colors.muted,
      ),
    ),
  );
}

/// Coloured banner: what is expected now (`.ban`).
class _Banner extends ConsumerWidget {
  const _Banner({required this.ticket});
  final Ticket ticket;

  String _text(BuildContext context, WidgetRef ref, AppLocalizations l) {
    final t = ticket;
    final c = t.lastCycle;
    String d(DateTime? x) => x == null ? '—' : fmtDate(x);
    switch (t.display) {
      case DisplayStatus.received:
        return l.bReceived(agoText(context, t.receivedAt));
      case DisplayStatus.atSoficlef:
        final bon = c?.bonNumber ?? t.currentBon ?? '';
        final agent = bon.isEmpty
            ? null
            : ref.watch(shipmentProvider(bon)).value?.agent.fullName;
        return l.bAt(ltr(bon), d(c?.sentAt), agent ?? '—');
      case DisplayStatus.missing:
        return l.bMissing(ltr(c?.returnDocNumber ?? '—'));
      case DisplayStatus.ready:
        return t.shopCheck == 'ok' ? l.bReadyOk : l.bReady(d(c?.returnedAt));
      case DisplayStatus.exchange:
        return l.bExchange(d(c?.returnedAt));
      case DisplayStatus.notRepaired:
        return l.bNotRepaired(d(c?.returnedAt));
      case DisplayStatus.hg:
        return l.bHg(d(c?.returnedAt));
      case DisplayStatus.avoir:
        return l.bAvoir(d(c?.returnedAt));
      case DisplayStatus.toResend:
        return l.bToResend('${t.cycles.length + 1}');
      case DisplayStatus.delivered:
        return l.bDelivered(
          d(tsToDate(t.delivery?['at'])),
          '${t.delivery?['to'] ?? '—'}',
        );
      case DisplayStatus.cancelled:
        final reason = t.cancelReason;
        final base = l.bCancelled;
        return reason == null ? base : '$base « $reason »';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final t = ticket;
    final notified = t.notifiedAt;
    return Container(
      key: const Key('ticket-banner'),
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: c.status(t.display).bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusPill(t.display),
          const SizedBox(height: 6),
          Text(
            _text(context, ref, l),
            style: TextStyle(fontSize: 13, height: 1.5, color: c.ink),
          ),
          if (t.cycles.isNotEmpty ||
              (notified != null && t.status != TicketStatus.delivered)) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (t.cycles.isNotEmpty) _Meta(l.cycleN('${t.cycles.length}')),
                if (notified != null && t.status != TicketStatus.delivered)
                  _Meta('${l.notified} · ${fmtDateTime(notified)}'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 7,
        vertical: 2,
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, color: context.colors.ink),
      ),
    ),
  );
}

/// Link to the order this device came in with.
class _ReceptionLink extends ConsumerWidget {
  const _ReceptionLink({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final total = ref
        .watch(receptionProvider(ticket.receptionId))
        .value
        ?.unitCount;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 10),
      child: InkWell(
        key: const Key('reception-link'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(Routes.reception(ticket.receptionId)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: c.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.rcpOf(ltr(ticket.receptionNumber)),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (total != null)
                      Text(
                        l.unitOf('${ticket.index}', '$total'),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final t = ticket;
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RefText(
            t.productRef,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          if (t.fault != null && t.fault!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(t.fault!),
          ],
          const SizedBox(height: 4),
          Text(
            l.recvOn(fmtDateTime(t.receivedAt)),
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          if (t.photoIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final id in t.photoIds) _Photo(photoId: id, ticketNumber: t.number)],
            ),
          ],
        ],
      ),
    );
  }
}

/// A thumbnail loaded from `photos/{id}`; tap opens it full screen.
class _Photo extends ConsumerStatefulWidget {
  const _Photo({required this.photoId, required this.ticketNumber});
  final String photoId;
  final String ticketNumber;

  @override
  ConsumerState<_Photo> createState() => _PhotoState();
}

class _PhotoState extends ConsumerState<_Photo> {
  late final Future<Uint8List?> _bytes = ref
      .read(photoStoreProvider)
      .load(widget.photoId);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snap) {
        final bytes = snap.data;
        return InkWell(
          key: Key('photo-${widget.photoId}'),
          borderRadius: BorderRadius.circular(10),
          onTap: bytes == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) => _PhotoViewer(bytes: bytes, photoId: widget.photoId, ticketNumber: widget.ticketNumber),
                  ),
                ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 72,
              height: 72,
              child: bytes == null
                  ? ColoredBox(
                      color: c.surface2,
                      child: snap.connectionState == ConnectionState.done
                          ? Icon(Icons.broken_image_outlined, color: c.muted)
                          : const Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                    )
                  : Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      cacheWidth: 216,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Full-screen photo. The admin can delete it for good from here.
class _PhotoViewer extends ConsumerWidget {
  const _PhotoViewer({required this.bytes, required this.photoId, required this.ticketNumber});
  final Uint8List bytes;
  final String photoId;
  final String ticketNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      actions: [
        if (isAdminOf(ref))
          HardDeleteButton(
            key: const Key('photo-hard-delete'),
            onPressed: () async {
              final navigator = Navigator.of(context);
              final gone = await confirmHardDelete(
                context,
                AppLocalizations.of(context).hdPhoto(ticketNumber),
                (service, by) => service.photo(by: by, photoId: photoId),
              );
              if (gone) navigator.pop();
            },
          ),
      ],
    ),
    body: Center(child: InteractiveViewer(child: Image.memory(bytes))),
  );
}
