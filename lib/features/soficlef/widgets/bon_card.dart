import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/models/people.dart';
import '../../../core/widgets/ref_text.dart';
import '../../../l10n/app_localizations.dart';
import '../../tickets/widgets/cycle_card.dart' show fmtDate;

/// One row of the bon: a reference, how many units left, and (optionally) how many came back.
class BonLine {
  const BonLine({required this.ref, required this.qty, this.returned});
  final String ref;
  final int qty;
  final int? returned;
}

/// The digital copy of the paper "Bon de réception réparation" (`.bon` in the
/// prototype): number, date, agent, then a table reference x quantity and a total.
///
/// When [showReturned] is true a third column "came back" is shown; each line
/// should then carry `returned`, and [returnedTotal] is the total of that column.
class BonCard extends StatelessWidget {
  const BonCard({
    super.key,
    required this.bonNumber,
    required this.date,
    required this.agent,
    required this.lines,
    this.showReturned = false,
    this.returnedTotal,
  });

  final String bonNumber;
  final DateTime date;
  final SoficlefAgent agent;
  final List<BonLine> lines;
  final bool showReturned;
  final int? returnedTotal;

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final total = lines.fold<int>(0, (s, l) => s + l.qty);
    final retTotal = returnedTotal ?? lines.fold<int>(0, (s, l) => s + (l.returned ?? 0));
    final colors = context.colors;
    final paper = colors.surface;
    final paperLine = colors.line;
    final paperInk = colors.ink;
    final paperMuted = colors.muted;
    final head = colors.surface2;

    Widget cell(Widget child, {bool first = false, Color? bg}) => Container(
          color: bg,
          constraints: BoxConstraints(minWidth: first ? 0 : 64),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 4, vertical: 6),
          alignment: first ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
          child: child,
        );
    Widget numText(String s, {bool bold = false}) => RefText(
          s,
          style: TextStyle(fontSize: 13, color: paperInk, fontWeight: bold ? FontWeight.w700 : FontWeight.w500),
        );
    TextStyle headStyle() => (theme.bodySmall ?? const TextStyle()).copyWith(fontSize: 11, color: paperMuted);

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 12),
      padding: const EdgeInsetsDirectional.all(13),
      decoration: BoxDecoration(
        color: paper,
        border: Border.all(color: paperLine),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 14, offset: Offset(0, 6), spreadRadius: -10)],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: paperInk),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsetsDirectional.only(bottom: 7),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: paperInk, width: 2))),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Row(
                      textBaseline: TextBaseline.alphabetic,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      children: [
                        Flexible(
                          child: Text(
                            t.tShip('').trim(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 6),
                        RefText(
                          bonNumber.isEmpty ? '—' : bonNumber,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: paperInk),
                        ),
                      ],
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(fmtDate(date), style: const TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.person_outline, size: 15, color: paperMuted),
                Text(agent.fullName, style: TextStyle(fontSize: 12.5, color: paperMuted)),
                if (agent.phone.isNotEmpty)
                  RefText(
                    formatPhone(agent.phone),
                    style: TextStyle(fontSize: 12.5, color: paperMuted, fontWeight: FontWeight.w500),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Table(
              columnWidths: {
                0: const FlexColumnWidth(),
                1: const IntrinsicColumnWidth(),
                if (showReturned) 2: const IntrinsicColumnWidth(),
              },
              border: TableBorder(horizontalInside: BorderSide(color: paperLine)),
              children: [
                TableRow(children: [
                  cell(Text(t.cRef, style: headStyle()), first: true, bg: head),
                  cell(Text(t.cQty, style: headStyle()), bg: head),
                  if (showReturned) cell(Text(t.came, style: headStyle()), bg: head),
                ]),
                for (final l in lines)
                  TableRow(children: [
                    cell(RefText(l.ref, style: TextStyle(fontSize: 13, color: paperInk)), first: true),
                    cell(numText(_two(l.qty))),
                    if (showReturned) cell(numText('${l.returned ?? 0}')),
                  ]),
                TableRow(children: [
                  cell(Text(t.total, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)), first: true),
                  cell(numText(_two(total), bold: true)),
                  if (showReturned) cell(numText('$retTotal', bold: true)),
                ]),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A [BonLine] list from `(reference, count)` pairs, keeping first-seen order.
List<BonLine> bonLinesFromRefs(Iterable<String> refs, {Map<String, int>? returned}) {
  final counts = <String, int>{};
  for (final r in refs) {
    counts[r] = (counts[r] ?? 0) + 1;
  }
  return [for (final e in counts.entries) BonLine(ref: e.key, qty: e.value, returned: returned?[e.key])];
}
