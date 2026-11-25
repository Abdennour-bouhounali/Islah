import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/models/soficlef_docs.dart';
import '../../journal/log_sentence.dart';
import '../../../core/models/ticket.dart';
import '../../../core/models/ticket_status.dart';
import 'cycle_card.dart';

String? _noteOf(LogEntry e) {
  final n = e.data['note'] ?? e.data['reason'];
  return n is String && n.trim().isNotEmpty ? n : null;
}

/// History of the device, newest first (`.tl`).
class TicketTimeline extends StatelessWidget {
  const TicketTimeline({super.key, required this.logs, required this.ticket});

  final List<LogEntry> logs;
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sorted = [...logs]..sort((a, b) {
        final x = a.at, y = b.at;
        if (x == null && y == null) return 0;
        if (x == null) return -1; // pending write is the newest
        if (y == null) return 1;
        return y.compareTo(x);
      });
    return Container(
      key: const Key('timeline'),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsetsDirectional.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sorted.length; i++) _Item(entry: sorted[i], ticket: ticket, last: i == sorted.length - 1),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.entry, required this.ticket, required this.last});
  final LogEntry entry;
  final Ticket ticket;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final note = _noteOf(entry);
    final at = entry.at;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: c.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.surface2, width: 3),
                  ),
                ),
                if (!last) Expanded(child: Container(width: 1.5, color: c.line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    logSentence(context, entry, ticket: ticket),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.45),
                  ),
                  if (note != null)
                    Text('« $note »', style: TextStyle(fontSize: 12.5, color: c.status(DisplayStatus.toResend).fg)),
                  Text.rich(
                    TextSpan(children: [
                      if (at != null)
                        WidgetSpan(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(fmtDateTime(at), style: TextStyle(fontSize: 11.5, color: c.muted)),
                          ),
                        )
                      else
                        const TextSpan(text: '…'),
                      TextSpan(text: ' · ${entry.by.name}'),
                    ]),
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
