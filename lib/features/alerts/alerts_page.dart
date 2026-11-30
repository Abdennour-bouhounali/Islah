import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/queries.dart';
import '../../core/models/ticket.dart';
import '../../core/widgets/ref_text.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/retry_view.dart';
import '../tickets/widgets/ticket_row.dart';
import '../../core/widgets/search_field.dart';

/// "Needs follow-up": NO LIVRE to claim, H.G waiting for the customer,
/// devices to send again, devices late at SOFICLEF, devices nobody collected.
class AlertsPage extends ConsumerStatefulWidget {
  const AlertsPage({super.key});

  @override
  ConsumerState<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends ConsumerState<AlertsPage> {
  String _q = '';

  List<Ticket> _f(List<Ticket> l) => [
    for (final t in l)
      if (matchesQuery(_q, [t.customer.name, t.customer.phone, t.number, t.productRef, t.lastCycle?.bonNumber])) t,
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final async = ref.watch(alertsProvider);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.tAlerts)),
      body: Column(
        children: [
          SearchField(key: const Key('alerts-search'), hint: l.search, onChanged: (v) => setState(() => _q = v)),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) {
                debugPrint('$e\n$st');
                return RetryView(onRetry: () => ref.invalidate(activeTicketsProvider));
              },
              data: (all) {
                final a = Alerts(
                  missing: _f(all.missing),
                  hg: _f(all.hg),
                  resend: _f(all.resend),
                  late: _f(all.late),
                  uncollected: _f(all.uncollected),
                );
                if (a.total == 0) {
                  return Center(
                    key: const Key('alerts-empty'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_outline, size: 32, color: c.muted),
                        const SizedBox(height: 8),
                        Text(l.alNone, style: TextStyle(color: c.muted)),
                      ],
                    ),
                  );
                }
                InlineSpan phone(Ticket t) => _mono(context, formatPhone(t.customer.phone));
                return ListView(
                  key: const Key('alerts-list'),
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 24),
                  children: [
                    ..._group('missing', l.alMissing, a.missing, (t) => WidgetSpan(child: _AgentDetail(ticket: t))),
                    ..._group('hg', l.alHg, a.hg, phone),
                    ..._group('resend', l.alResend, a.resend, null),
                    ..._group('late', l.alLate, a.late, (t) {
                      final cy = t.lastCycle!;
                      return TextSpan(
                        children: [
                          _mono(context, 'N° ${cy.bonNumber}'),
                          TextSpan(text: ' · ${l.agoDays(daysBetween(cy.sentAt, now))}'),
                        ],
                      );
                    }),
                    ..._group('unc', l.alUnc, a.uncollected, (t) {
                      final back = t.lastCycle?.returnedAt ?? t.receivedAt;
                      return TextSpan(
                        children: [
                          phone(t),
                          TextSpan(text: ' · ${l.agoDays(daysBetween(back, now))}'),
                        ],
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// A titled group with its count; nothing when empty.
  List<Widget> _group(String key, String title, List<Ticket> tickets, InlineSpan Function(Ticket t)? detail) {
    if (tickets.isEmpty) return const [];
    return [
      _GroupTitle(key: Key('alerts-$key'), title: title, count: tickets.length),
      for (final t in tickets) TicketRow(t, key: Key('alert-$key-${t.id}'), detail: detail?.call(t)),
    ];
  }
}

/// Left-to-right monospace text inside a sentence (numbers, phones).
InlineSpan _mono(BuildContext context, String text) => WidgetSpan(
  alignment: PlaceholderAlignment.baseline,
  baseline: TextBaseline.alphabetic,
  child: RefText(
    text,
    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.colors.muted),
  ),
);

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({super.key, required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 14, bottom: 8, start: 2),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.muted),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(9)),
            child: Text(
              '$count',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who to claim a NO LIVRE device from: the agent who took the bon, and their phone.
class _AgentDetail extends ConsumerWidget {
  const _AgentDetail({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final bon = ticket.lastCycle?.bonNumber ?? ticket.currentBon ?? '';
    final agent = bon.isEmpty ? null : ref.watch(shipmentProvider(bon)).value?.agent;
    final style = TextStyle(fontSize: 12, color: c.muted);
    if (agent == null) {
      return bon.isEmpty
          ? const SizedBox.shrink()
          : RefText('N° $bon', style: style.copyWith(fontWeight: FontWeight.w500));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(agent.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        ),
        if (agent.phone.isNotEmpty) ...[
          Text(' · ', style: style),
          RefText(formatPhone(agent.phone), style: style.copyWith(fontWeight: FontWeight.w500)),
        ],
      ],
    );
  }
}
