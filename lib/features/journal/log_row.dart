import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/models/soficlef_docs.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDateTime;
import 'log_sentence.dart';

IconData _icon(String action) => switch (action) {
  LogAction.receptionCreate => Icons.add,
  LogAction.shipmentCreate => Icons.north_east,
  LogAction.returnCreate => Icons.south_west,
  LogAction.ticketCheck => Icons.check,
  LogAction.ticketNotify => Icons.chat_bubble_outline,
  LogAction.ticketDeliver => Icons.back_hand_outlined,
  LogAction.ticketReopen || LogAction.ticketResend => Icons.redo,
  LogAction.ticketCancel => Icons.block,
  LogAction.authLogin => Icons.lock_outline,
  LogAction.customerCreate => Icons.person_outline,
  LogAction.userCreate ||
  LogAction.userUpdate ||
  LogAction.userDisable ||
  LogAction.userEnable ||
  LogAction.userDelete => Icons.group_outlined,
  _ => Icons.history,
};

/// One line of activity (`lgRow`). Tapping opens the first ticket of the entry, if any.
class LogRow extends StatelessWidget {
  const LogRow(this.entry, {super.key});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final target = entry.ticketIds.isEmpty ? null : entry.ticketIds.first;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 7),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: target == null
              ? null
              : () => context.push(Routes.ticket(target)),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(_icon(entry.action), size: 17, color: c.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              entry.by.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            entry.at == null ? '' : fmtDateTime(entry.at!),
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: c.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        logSentence(context, entry),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
