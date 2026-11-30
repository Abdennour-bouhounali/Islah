import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/queries.dart';
import '../../core/models/soficlef_docs.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/ref_text.dart';
import '../../l10n/app_localizations.dart';
import '../../core/widgets/search_field.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDate;

/// Bons archive, newest first. Ported from `V.ships`.
class ShipmentsPage extends ConsumerWidget {
  const ShipmentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final list = ref.watch(shipmentListProvider(false));
    return Scaffold(
      appBar: AppBar(title: Text(t.tShips)),
      body: SearchableBody(
        fieldKey: const Key('shipments-search'),
        hint: t.searchBon,
        builder: (context, q) => list.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(child: Text(t.errGeneric)),
          data: (all) {
            final items = [
              for (final sh in all)
                if (matchesQuery(q, [sh.bonNumber, sh.agent.fullName, sh.agent.phone, ...sh.lines.map((l) => l.ref)])) sh,
            ];
            return items.isEmpty
                ? Center(
                    key: const Key('shipments-empty'),
                    child: Text(t.none, style: TextStyle(color: c.muted)),
                  )
                : ListView.separated(
                    padding: const EdgeInsetsDirectional.all(14),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _ShipmentCard(shipment: items[i]),
                  );
          },
        ),
      ),
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({required this.shipment});
  final Shipment shipment;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final done = c.status(DisplayStatus.ready);
    final n = shipment.unitCount;
    final back = shipment.returnedCount;
    final frac = n == 0 ? 0.0 : (back / n).clamp(0.0, 1.0);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('shipment-${shipment.bonNumber}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(Routes.shipment(shipment.bonNumber)),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(11)),
                child: Icon(Icons.description_outlined, color: c.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        RefText('N° ${shipment.bonNumber}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        if (shipment.closed) ...[
                          const SizedBox(width: 8),
                          Container(
                            key: const Key('shipment-closed-mark'),
                            padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: done.bg, borderRadius: BorderRadius.circular(6)),
                            child: Text(
                              t.closed,
                              style: TextStyle(color: done.fg, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(fmtDate(shipment.date), style: TextStyle(color: c.muted, fontSize: 12.5)),
                        ),
                        Text(' · ', style: TextStyle(color: c.muted)),
                        Flexible(
                          child: Text(
                            shipment.agent.fullName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.muted, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: LinearProgressIndicator(
                        key: Key('shipment-progress-${shipment.bonNumber}'),
                        value: frac,
                        minHeight: 5,
                        backgroundColor: c.line,
                        color: done.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.retOf('$back', '$n'),
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
