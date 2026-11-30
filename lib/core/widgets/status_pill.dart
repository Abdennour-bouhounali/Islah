import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/app_localizations.dart';
import '../models/ticket_status.dart';

/// The word for [status] (`ST` in the prototype).
String statusLabel(AppLocalizations l, DisplayStatus status) => switch (status) {
      DisplayStatus.received => l.stReceived,
      DisplayStatus.atSoficlef => l.stAtSoficlef,
      DisplayStatus.missing => l.stMissing,
      DisplayStatus.ready => l.stReady,
      DisplayStatus.exchange => l.stExchange,
      DisplayStatus.notRepaired => l.stNotRepaired,
      DisplayStatus.hg => l.stHg,
      DisplayStatus.avoir => l.stAvoir,
      DisplayStatus.toResend => l.stToResend,
      DisplayStatus.delivered => l.stDelivered,
      DisplayStatus.cancelled => l.stCancelled,
    };

/// A status, always shown as colour and word together (`.pill` in the prototype).
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key, this.suffix});

  final DisplayStatus status;

  /// Text added after the label, e.g. a count.
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final label = statusLabel(AppLocalizations.of(context), status);
    return _Pill(
      text: '$label${suffix ?? ''}',
      color: context.colors.status(status),
    );
  }
}

/// The verdict printed on a SOFICLEF return, shown exactly as printed (`code`),
/// in the colours of the status it leads to. NO LIVRE uses the `missing` colours.
class VerdictPill extends StatelessWidget {
  const VerdictPill(this.verdict, {super.key});

  final Verdict verdict;

  @override
  Widget build(BuildContext context) {
    final result = verdict.resultStatus;
    final status = result == null
        ? DisplayStatus.missing
        : DisplayStatus.values.byName(result.name);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: _Pill(text: verdict.code, color: context.colors.status(status)),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

  final String text;
  final StatusColor color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 9,
          vertical: 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color.fg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              text,
              maxLines: 1,
              style: TextStyle(
                color: color.fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
