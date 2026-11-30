import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/models/ticket.dart';
import '../../../core/widgets/ref_text.dart';
import '../../../core/widgets/status_pill.dart';

/// "ago" text of the prototype (`ago(days)`), digits always 0-9.
String agoText(BuildContext context, DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final today = now ?? DateTime.now();
  final n = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(at.year, at.month, at.day)).inDays;
  final d = n < 0 ? 0 : n;
  return AppLocalizations.of(context).agoDays(d);
}

/// One device in a list (`tkRow`): reference, status, customer, number, age, cycle badge.
class TicketRow extends StatelessWidget {
  const TicketRow(this.ticket, {super.key, this.detail});

  final Ticket ticket;

  /// Replaces the "n days ago" text of the third line (`x` of `tkRow`), e.g.
  /// the bon and how long it has been away in the alerts.
  final InlineSpan? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(color: c.muted);
    final cycles = ticket.cycleCount;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push(Routes.ticket(ticket.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 11,
                vertical: 10,
              ),
              child: Row(
                children: [
                  _Thumb(icon: Icons.devices_other_outlined),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 7,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            RefText(ticket.productRef),
                            StatusPill(ticket.display),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                ticket.customer.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            Text(' · ', style: theme.textTheme.bodySmall),
                            RefText(
                              ticket.number,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        Text.rich(
                          TextSpan(
                            children: [
                              detail ??
                                  TextSpan(
                                    text: agoText(
                                      context,
                                      ticket.updatedAt ?? ticket.receivedAt,
                                    ),
                                  ),
                              if (cycles > 1) ...[
                                const TextSpan(text: ' · '),
                                TextSpan(
                                  text: l.cycleN('$cycles'),
                                  style: TextStyle(
                                    color: c.action,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          style: small,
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

class _Thumb extends StatelessWidget {
  const _Thumb({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 22, color: c.primary),
    );
  }
}
