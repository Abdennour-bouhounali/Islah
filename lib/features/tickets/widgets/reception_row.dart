import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/models/ticket.dart';
import '../../../core/models/ticket_status.dart';
import '../../../core/widgets/ref_text.dart';
import '../../../core/widgets/status_pill.dart';
import 'cycle_card.dart' show fmtDate;

/// One reception in a list (`rcRow`): number, unit count, customer, date,
/// delivered progress bar and a mini status pill per status.
class ReceptionRow extends StatelessWidget {
  const ReceptionRow(this.reception, {super.key});

  final Reception reception;

  /// Pills shown, in display order. `at_soficlef` counts include missing ones, so they are split here.
  List<(DisplayStatus, int)> get _pills {
    final counts = reception.counts;
    final missing = counts['missing'] ?? 0;
    final out = <(DisplayStatus, int)>[];
    for (final s in DisplayStatus.values) {
      if (s == DisplayStatus.cancelled) continue;
      final n = switch (s) {
        DisplayStatus.missing => missing,
        DisplayStatus.atSoficlef =>
          (counts[TicketStatus.atSoficlef.wire] ?? 0) - missing,
        _ => counts[TicketStatus.values.byName(s.name).wire] ?? 0,
      };
      if (n > 0) out.add((s, n));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final total = reception.unitCount;
    final done = reception.counts[TicketStatus.delivered.wire] ?? 0;
    final progress = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push(Routes.reception(reception.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 11,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.back_hand_outlined,
                      size: 22,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            RefText(reception.number),
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.surface2,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$total',
                                key: const Key('reception-units'),
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  fontFamily: AppTheme.mono,
                                  fontFamilyFallback: AppTheme.monoFallback,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${reception.customer.name} · ${fmtDate(reception.createdAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            top: 5,
                            bottom: 2,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 5,
                              backgroundColor: c.line,
                              color: c.status(DisplayStatus.delivered).fg,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(top: 3),
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final (s, n) in _pills)
                                StatusPill(s, suffix: ' $n'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: c.muted.withValues(alpha: 0.6),
                    textDirection: Directionality.of(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
