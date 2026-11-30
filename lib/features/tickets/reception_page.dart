import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/ticket_transitions.dart' show missingCountKey;
import '../../core/data/queries.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';

import '../admin/hard_delete.dart';
import '../handover/handover_actions.dart';
import 'widgets/customer_card.dart';
import 'widgets/cycle_card.dart';
import 'widgets/retry_view.dart';
import 'widgets/ticket_row.dart';

/// The order view: customer, counts per status and the devices grouped by reference.
class ReceptionPage extends ConsumerWidget {
  const ReceptionPage({super.key, required this.receptionId});

  final String receptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final rec = ref.watch(receptionProvider(receptionId));
    return rec.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, st) {
        debugPrint('$e\n$st');
        return Scaffold(
          appBar: AppBar(),
          body: KeyedSubtree(
            key: const Key('reception-error'),
            child: RetryView(onRetry: () => ref.invalidate(receptionProvider(receptionId))),
          ),
        );
      },
      data: (r) {
        if (r == null) {
          return Scaffold(appBar: AppBar(), body: Center(key: const Key('reception-missing'), child: Text(l.none)));
        }
        return _ReceptionView(reception: r);
      },
    );
  }
}

class _ReceptionView extends ConsumerWidget {
  const _ReceptionView({required this.reception});
  final Reception reception;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final r = reception;
    final tickets = ref.watch(receptionTicketsProvider(r.id));
    final groups = _groups(r, tickets.value ?? const []);
    // Back in the shop, waiting for the customer.
    final hand = [
      for (final t in tickets.value ?? const <Ticket>[])
        if (t.status.isHandover) t,
    ];

    return Scaffold(
      appBar: AppBar(
        title: RefText(r.number),
        actions: [
          if (isAdminOf(ref))
            HardDeleteButton(
              key: const Key('reception-hard-delete'),
              onPressed: () async {
                final router = GoRouter.maybeOf(context);
                final gone = await confirmHardDelete(
                  context,
                  l.hdReception(r.number),
                  (service, by) => service.reception(by: by, receptionId: r.id),
                );
                if (gone && router != null && router.canPop()) router.pop();
              },
            ),
        ],
      ),
      bottomNavigationBar: hand.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          key: const Key('rcp-notify'),
                          onPressed: () => notifyCustomer(context, hand),
                          icon: const Icon(Icons.chat_bubble_outline, size: 18),
                          label: Text(l.aNotify),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          key: const Key('rcp-deliver'),
                          onPressed: () => deliverTickets(context, hand),
                          icon: const Icon(Icons.back_hand_outlined, size: 18),
                          label: Text(l.aDeliverN('${hand.length}')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          Container(
            key: const Key('reception-header'),
            padding: const EdgeInsetsDirectional.fromSTEB(13, 12, 13, 12),
            margin: const EdgeInsetsDirectional.only(bottom: 10),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l.nUnits(r.unitCount)} · ${l.recvOn(fmtDateTime(r.createdAt))}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                _Counts(counts: r.counts),
              ],
            ),
          ),
          CustomerCard.snap(r.customer, onWhatsapp: hand.isEmpty ? null : () => notifyCustomer(context, hand)),
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 14, bottom: 4, start: 2),
            child: Text(l.secProducts,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.muted)),
          ),
          if (tickets.isLoading)
            const Padding(padding: EdgeInsetsDirectional.all(16), child: Center(child: CircularProgressIndicator()))
          else if (tickets.hasError)
            Text(l.errGeneric)
          else
            for (final g in groups) _Group(group: g),
        ],
      ),
    );
  }

  /// Groups by reference, in the order of the reception lines (then by first appearance).
  List<({String ref, List<Ticket> tickets})> _groups(Reception r, List<Ticket> all) {
    final order = <String>[];
    for (final line in r.lines) {
      if (!order.contains(line.ref)) order.add(line.ref);
    }
    for (final t in all) {
      if (!order.contains(t.productRef)) order.add(t.productRef);
    }
    return [
      for (final ref in order)
        if (all.any((t) => t.productRef == ref)) (ref: ref, tickets: all.where((t) => t.productRef == ref).toList()),
    ];
  }
}

/// Mini status pills with their count. `missing` is shown on its own and is also counted in `at_soficlef`.
class _Counts extends StatelessWidget {
  const _Counts({required this.counts});
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final pills = <Widget>[];
    for (final s in DisplayStatus.values) {
      final key = switch (s) {
        DisplayStatus.missing => missingCountKey,
        _ => TicketStatus.values.byName(s.name).wire,
      };
      final n = counts[key] ?? 0;
      if (n > 0) pills.add(StatusPill(s, key: Key('count-${s.name}'), suffix: ' $n'));
    }
    return Wrap(spacing: 6, runSpacing: 6, children: pills);
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.group});
  final ({String ref, List<Ticket> tickets}) group;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(2, 12, 2, 6),
          child: Row(
            children: [
              RefText(group.ref, key: Key('group-${group.ref}')),
              const SizedBox(width: 8),
              Text('×${group.tickets.length}', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        for (final t in group.tickets) TicketRow(t, key: Key('row-${t.id}')),
      ],
    );
  }
}
