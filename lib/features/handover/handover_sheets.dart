import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/data/handover_contracts.dart';
import '../../core/models/people.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';

/// What the message says about a device, by status (`mw_*`).
String _outcomeWord(AppLocalizations l, TicketStatus s) => switch (s) {
      TicketStatus.ready => l.mwReady,
      TicketStatus.exchange => l.mwExchange,
      TicketStatus.notRepaired => l.mwNotRepaired,
      TicketStatus.hg => l.mwHg,
      TicketStatus.avoir => l.mwAvoir,
      _ => '',
    };

/// The WhatsApp message for [tickets] (devices of one order waiting for their
/// customer): greeting, one line per reference and outcome, closing line.
String notifyMessage(AppLocalizations l, List<Ticket> tickets) {
  final first = tickets.first;
  final firstName = first.customer.name.trim().split(RegExp(r'\s+')).first;
  final groups = <String, List<Ticket>>{};
  for (final t in tickets) {
    groups.putIfAbsent('${t.productRef}|${t.status.wire}', () => []).add(t);
  }
  final lines = [
    for (final g in groups.values)
      '• ${g.first.productRef}${g.length > 1 ? ' ×${g.length}' : ''} : ${_outcomeWord(l, g.first.status)}',
  ];
  return [l.msgHead(firstName, first.receptionNumber), ...lines, l.msgTail].join('\n');
}

/// "Tell the customer": shows the message and asks how it was sent.
/// Returns the channel, or null when dismissed. The caller opens WhatsApp and
/// records the notification.
Future<NotifyVia?> showNotifySheet(BuildContext context, List<Ticket> tickets) {
  return showModalBottomSheet<NotifyVia>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) {
      final l = AppLocalizations.of(sheet);
      final c = sheet.colors;
      final theme = Theme.of(sheet);
      final customer = tickets.first.customer;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.tNotify, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              _CustomerLine(customer: customer),
              const SizedBox(height: 12),
              Container(
                key: const Key('notify-message'),
                padding: const EdgeInsetsDirectional.all(12),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14)),
                child: Text(notifyMessage(l, tickets), style: const TextStyle(fontSize: 13.5, height: 1.6)),
              ),
              const SizedBox(height: 14),
              if (customer.hasWhatsapp) ...[
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    key: const Key('notify-wa'),
                    style: FilledButton.styleFrom(backgroundColor: c.whatsapp, foregroundColor: Colors.white),
                    onPressed: () => Navigator.of(sheet).pop(NotifyVia.whatsapp),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: Text(l.openWa),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  key: const Key('notify-phone'),
                  onPressed: () => Navigator.of(sheet).pop(NotifyVia.phone),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: Text(l.byPhone),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(
                  key: const Key('sheet-dismiss'),
                  onPressed: () => Navigator.of(sheet).pop(),
                  child: Text(l.cancel),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _CustomerLine extends StatelessWidget {
  const _CustomerLine({required this.customer, this.trailing});
  final CustomerSnap customer;

  /// Shown instead of the phone (LTR, monospace).
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Flexible(
          child: Text(customer.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted)),
        ),
        Text(' · ', style: TextStyle(color: c.muted)),
        RefText(trailing ?? formatPhone(customer.phone), style: TextStyle(color: c.muted, fontSize: 13)),
      ],
    );
  }
}

/// What the deliver sheet returns.
typedef DeliverChoice = ({List<String> ticketIds, DeliveryMode mode, String to, String? note});

/// "Hand over": every device of the lot is ticked, untick what stays; then the
/// mode and who received it. Returns null when dismissed.
Future<DeliverChoice?> showDeliverSheet(BuildContext context, List<Ticket> tickets) {
  return showModalBottomSheet<DeliverChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _DeliverSheet(tickets: tickets),
  );
}

class _DeliverSheet extends StatefulWidget {
  const _DeliverSheet({required this.tickets});
  final List<Ticket> tickets;

  @override
  State<_DeliverSheet> createState() => _DeliverSheetState();
}

class _DeliverSheetState extends State<_DeliverSheet> {
  late final Set<String> _selected = {for (final t in widget.tickets) t.id};
  late final TextEditingController _to = TextEditingController(text: widget.tickets.first.customer.name);
  final TextEditingController _note = TextEditingController();
  DeliveryMode _mode = DeliveryMode.pickup;

  @override
  void dispose() {
    _to.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (_selected.isEmpty) return;
    final to = _to.text.trim();
    final note = _note.text.trim();
    Navigator.of(context).pop<DeliverChoice>((
      // Label order, whatever the order of the taps.
      ticketIds: [
        for (final t in widget.tickets)
          if (_selected.contains(t.id)) t.id,
      ],
      mode: _mode,
      to: to.isEmpty ? widget.tickets.first.customer.name : to,
      note: note.isEmpty ? null : note,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final theme = Theme.of(context);
    final first = widget.tickets.first;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.tDeliver, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              _CustomerLine(customer: first.customer, trailing: first.receptionNumber),
              const SizedBox(height: 10),
              for (final t in widget.tickets)
                _UnitCheck(
                  key: Key('deliver-unit-${t.id}'),
                  ticket: t,
                  selected: _selected.contains(t.id),
                  onTap: () => setState(() {
                    if (!_selected.remove(t.id)) _selected.add(t.id);
                  }),
                ),
              const SizedBox(height: 8),
              Text(l.fMode, style: TextStyle(fontSize: 12.5, color: c.muted)),
              const SizedBox(height: 6),
              SegmentedButton<DeliveryMode>(
                key: const Key('deliver-mode'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: DeliveryMode.pickup, label: Text(l.modePickup)),
                  ButtonSegment(value: DeliveryMode.shipped, label: Text(l.modeShipped)),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('deliver-to'),
                controller: _to,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: l.fTo),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('deliver-note'),
                controller: _note,
                decoration: InputDecoration(labelText: l.fNote),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  key: const Key('deliver-confirm'),
                  onPressed: _selected.isEmpty ? null : _submit,
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(l.confirmDel(_selected.length)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(
                  key: const Key('sheet-dismiss'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One tickable device of the deliver sheet (`.ck`).
class _UnitCheck extends StatelessWidget {
  const _UnitCheck({super.key, required this.ticket, required this.selected, required this.onTap});
  final Ticket ticket;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 6),
      child: Material(
        color: c.bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.check_box : Icons.check_box_outline_blank,
                    color: selected ? c.action : c.muted,
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: RefText(ticket.productRef)),
                  const SizedBox(width: 6),
                  RefText('-${ticket.index}', style: TextStyle(color: c.muted, fontSize: 12.5)),
                  const Spacer(),
                  StatusPill(ticket.display),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
