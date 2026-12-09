import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/queries.dart';
import '../../core/models/soficlef_docs.dart';
import '../../core/models/ticket_status.dart';
import '../../core/models/ticket.dart';
import '../../core/widgets/bottom_action.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import '../../core/widgets/search_field.dart';
import '../admin/admin_edit_sheets.dart';
import '../admin/hard_delete.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDate, ltr;
import 'widgets/bon_card.dart';

/// One bon: its paper copy, the agent, and the devices that left with it. Ported from `V.ship`.
class ShipmentPage extends ConsumerWidget {
  const ShipmentPage({super.key, required this.bonNumber});
  final String bonNumber;

  Future<void> _call(BuildContext context, String phone) async {
    final msg = AppLocalizations.of(context).errGeneric;
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(
        Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'\D'), '')),
        mode: LaunchMode.externalApplication,
      );
    } catch (e, st) {
      debugPrint('call failed: $e\n$st');
    }
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final async = ref.watch(shipmentProvider(bonNumber));
    // The bon is live but its devices are read once: reload them when a return changes the count.
    ref.listen(shipmentProvider(bonNumber), (prev, next) {
      final before = prev?.value?.returnedCount;
      final after = next.value?.returnedCount;
      if (before != null && after != null && before != after) {
        ref.invalidate(shipmentTicketsProvider(bonNumber));
      }
    });
    final title = t.tShip(bonNumber);

    return async.when(
      loading: () => Scaffold(appBar: AppBar(title: Text(title)), body: const Center(child: CircularProgressIndicator())),
      error: (_, _) => Scaffold(appBar: AppBar(title: Text(title)), body: Center(child: Text(t.errGeneric))),
      data: (sh) {
        if (sh == null) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: Center(
              key: const Key('shipment-missing'),
              child: Text(t.shipNotFound, style: TextStyle(color: c.muted)),
            ),
          );
        }
        final tickets = ref.watch(shipmentTicketsProvider(bonNumber));
        final returnedByRef = tickets.value == null ? null : _returnedByRef(sh, tickets.value!);
        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              if (sh.agent.phone.isNotEmpty)
                IconButton(
                  key: const Key('shipment-call'),
                  tooltip: t.aCall,
                  icon: const Icon(Icons.call_outlined),
                  onPressed: () => _call(context, sh.agent.phone),
                ),
              if (isAdminOf(ref)) ...[
                AdminEditButton(
                  key: const Key('shipment-edit'),
                  tooltip: t.aeBon,
                  onPressed: () async {
                    final router = GoRouter.of(context);
                    final number = await showBonHeaderSheet(context, sh);
                    if (number == null) return;
                    // A renumbered bon lives at another address.
                    if (number != sh.bonNumber) {
                      router.pushReplacement(Routes.shipment(number));
                    } else {
                      ref.invalidate(shipmentTicketsProvider(bonNumber));
                    }
                  },
                ),
                AdminEditButton(
                  key: const Key('shipment-add'),
                  tooltip: t.aeBonAdd,
                  icon: Icons.playlist_add,
                  onPressed: () async {
                    if (await showBonAddSheet(context, sh)) ref.invalidate(shipmentTicketsProvider(bonNumber));
                  },
                ),
                HardDeleteButton(
                  key: const Key('shipment-hard-delete'),
                  onPressed: () async {
                    final router = GoRouter.of(context);
                    final gone = await confirmHardDelete(
                      context,
                      t.hdShipment(sh.bonNumber),
                      (service, by) => service.shipment(by: by, bonNumber: sh.bonNumber),
                    );
                    if (gone && router.canPop()) router.pop();
                  },
                ),
              ],
            ],
          ),
          body: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 20),
            children: [
              BonCard(
                bonNumber: sh.bonNumber,
                date: sh.date,
                agent: sh.agent,
                showReturned: true,
                returnedTotal: sh.returnedCount,
                lines: [
                  for (final l in sh.lines) BonLine(ref: l.ref, qty: l.qty, returned: returnedByRef?[l.ref] ?? 0),
                ],
              ),
              if (sh.agent.phone.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(Icons.person_outline, size: 18, color: c.muted),
                      const SizedBox(width: 6),
                      Expanded(child: Text(sh.agent.fullName)),
                      RefText(formatPhone(sh.agent.phone)),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        key: const Key('shipment-call-agent'),
                        onPressed: () => _call(context, sh.agent.phone),
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: Text(t.aCall),
                      ),
                    ],
                  ),
                ),
              if (sh.scanPhotoId != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.check, size: 16, color: c.status(DisplayStatus.ready).fg),
                      const SizedBox(width: 6),
                      Text(t.scanOk, style: TextStyle(color: c.muted, fontSize: 13)),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 10, bottom: 8),
                child: Text(t.secUnits, style: Theme.of(context).textTheme.titleSmall),
              ),
              tickets.when(
                loading: () => const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
                error: (_, _) => Text(t.errGeneric),
                data: (list) => _DeviceList(tickets: list, bonNumber: sh.bonNumber),
              ),
              _Returns(bonNumber: sh.bonNumber),
            ],
          ),
          bottomNavigationBar: sh.closed
              ? null
              : SafeArea(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 12),
                      child: BottomAction(
                        key: const Key('shipment-return'),
                        label: t.aRet,
                        icon: Icons.move_to_inbox_outlined,
                        onPressed: () => context.push(Routes.returnFlow(bon: sh.bonNumber)),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  /// Units that physically came back, per reference: the cycle of this bon has `returnedAt`.
  Map<String, int> _returnedByRef(Shipment sh, List<Ticket> tickets) {
    final m = <String, int>{};
    for (final tk in tickets) {
      final back = tk.cycles.any((c) => c.bonNumber == sh.bonNumber && c.returnedAt != null);
      if (back) m[tk.productRef] = (m[tk.productRef] ?? 0) + 1;
    }
    return m;
  }
}

class _DeviceTile extends ConsumerWidget {
  const _DeviceTile({required this.ticket, required this.bonNumber});
  final Ticket ticket;
  final String bonNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    // The admin takes a device out of the bon while this bon is still its open trip.
    final last = ticket.cycles.isEmpty ? null : ticket.cycles.last;
    final removable = isAdminOf(ref) && last != null && last.bonNumber == bonNumber && last.returnId == null;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('ship-ticket-${ticket.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push(Routes.ticket(ticket.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: RefText(ticket.productRef)),
                            const SizedBox(width: 8),
                            Flexible(child: RefText(ticket.number, style: TextStyle(color: c.muted, fontSize: 12.5, fontWeight: FontWeight.w500))),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(ticket.customer.name, style: TextStyle(color: c.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  StatusPill(ticket.display),
                  if (removable)
                    IconButton(
                      key: Key('ship-remove-${ticket.id}'),
                      tooltip: AppLocalizations.of(context).aeBonRemove,
                      icon: const Icon(Icons.playlist_remove),
                      onPressed: () async {
                        if (await confirmBonRemove(context, bonNumber, ticket)) {
                          ref.invalidate(shipmentTicketsProvider(bonNumber));
                        }
                      },
                    )
                  else
                    const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Return documents that answered this bon; the admin can delete one.
class _Returns extends ConsumerWidget {
  const _Returns({required this.bonNumber});
  final String bonNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final list = ref.watch(returnsOfBonProvider(bonNumber)).value ?? const <ReturnDoc>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final admin = isAdminOf(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 14, bottom: 8),
          child: Text(t.secReturns, style: Theme.of(context).textTheme.titleSmall),
        ),
        for (final r in list)
          Container(
            key: Key('return-${r.id}'),
            margin: const EdgeInsetsDirectional.only(bottom: 6),
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.move_to_inbox_outlined, size: 18, color: c.primary),
                const SizedBox(width: 8),
                RefText(r.docNumber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${ltr(fmtDate(r.date))} · ${r.units.length}',
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ),
                if (admin)
                  AdminEditButton(
                    key: Key('return-edit-${r.id}'),
                    tooltip: t.aeReturn,
                    onPressed: () => showReturnHeaderSheet(context, r),
                  ),
                if (admin)
                  HardDeleteButton(
                    key: Key('return-hard-delete-${r.id}'),
                    onPressed: () => confirmHardDelete(
                      context,
                      t.hdReturn(r.docNumber),
                      (service, by) => service.returnDoc(by: by, returnId: r.id),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The devices of the bon, with a search box when there are many.
class _DeviceList extends StatefulWidget {
  const _DeviceList({required this.tickets, required this.bonNumber});
  final List<Ticket> tickets;
  final String bonNumber;

  @override
  State<_DeviceList> createState() => _DeviceListState();
}

class _DeviceListState extends State<_DeviceList> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final tk in widget.tickets)
        if (matchesQuery(_q, [tk.number, tk.productRef, tk.customer.name, tk.customer.phone])) tk,
    ];
    return Column(
      children: [
        if (widget.tickets.length > 6)
          SearchField(
            key: const Key('shipment-search'),
            hint: AppLocalizations.of(context).search,
            padding: const EdgeInsetsDirectional.only(bottom: 8),
            onChanged: (v) => setState(() => _q = v),
          ),
        for (final tk in shown) _DeviceTile(ticket: tk, bonNumber: widget.bonNumber),
      ],
    );
  }
}
