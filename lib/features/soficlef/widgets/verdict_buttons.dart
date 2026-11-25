import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/models/ticket_status.dart';

/// The six verdict buttons of a SOFICLEF return document, with the code exactly
/// as printed (REPAR, NO REPAR, H.G, AVOIR, ÉCHANGE, NO LIVRE), in the colours
/// of the status each one leads to (same as `VerdictPill`). Always left-to-right.
///
/// Each button has the key `Key('$keyPrefix-${verdict.wire}')`.
class VerdictButtons extends StatelessWidget {
  const VerdictButtons({super.key, required this.keyPrefix, required this.selected, required this.onSelected});

  final String keyPrefix;
  final Verdict? selected;
  final ValueChanged<Verdict> onSelected;

  static DisplayStatus statusOf(Verdict v) =>
      v.resultStatus == null ? DisplayStatus.missing : DisplayStatus.values.byName(v.resultStatus!.name);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        children: [
          for (final v in Verdict.values)
            Builder(builder: (context) {
              final col = c.status(statusOf(v));
              final on = selected == v;
              return Semantics(
                button: true,
                selected: on,
                child: InkWell(
                  key: Key('$keyPrefix-${v.wire}'),
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onSelected(v),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? col.fg : col.bg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: col.fg.withValues(alpha: on ? 1 : 0.35)),
                    ),
                    child: Text(
                      v.code,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: on ? Colors.white : col.fg,
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
