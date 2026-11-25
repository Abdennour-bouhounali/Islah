import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/models/ticket.dart';
import '../../../core/models/ticket_status.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/app_localizations.dart';

/// dd/MM/yyyy with digits 0-9 in every language.
String fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// dd/MM/yyyy HH:mm.
String fmtDateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${fmtDate(d)} ${two(d.hour)}:${two(d.minute)}';
}

/// Wraps a reference/number in an isolate so it stays left-to-right inside an Arabic sentence.
String ltr(String s) => '${String.fromCharCode(0x2066)}$s${String.fromCharCode(0x2069)}';

/// One trip to SOFICLEF (`.cy` in the prototype).
class CycleCard extends StatelessWidget {
  const CycleCard({super.key, required this.cycle});

  final Cycle cycle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final theme = Theme.of(context);
    final cy = cycle;
    final verdict = cy.verdict;
    final showIntervention =
        cy.intervention != null && verdict != null && verdict != Verdict.noLivre;
    final shop = cy.shopCheck;

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: BorderDirectional(start: BorderSide(color: c.primary, width: 3)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(l.cycleN('${cy.n}'), style: theme.textTheme.titleSmall),
              const Spacer(),
              InkWell(
                key: Key('cycle-bon-${cy.n}'),
                onTap: () => context.push(Routes.shipment(cy.bonNumber)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Center(
                    child: Text(
                      l.tShip(ltr(cy.bonNumber)),
                      style: TextStyle(color: c.primary, fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: _dateCell(context, l.sent, cy.sentAt)),
              Text(Directionality.of(context) == TextDirection.rtl ? '←' : '→', style: TextStyle(color: c.muted)),
              Expanded(child: _dateCell(context, l.came, cy.returnedAt, end: true)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (verdict != null) VerdictPill(verdict),
              if (showIntervention) Text(cy.intervention!, style: TextStyle(color: c.muted, fontSize: 12.5)),
              if (shop != null) _ShopChip(ok: shop == 'ok'),
            ],
          ),
          if (cy.shopCheckNote != null && cy.shopCheckNote!.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4),
              child: Text(
                '« ${cy.shopCheckNote} »',
                key: Key('cycle-note-${cy.n}'),
                style: TextStyle(fontSize: 12.5, color: c.status(DisplayStatus.toResend).fg),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dateCell(BuildContext context, String label, DateTime? date, {bool end = false}) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 8, horizontal: 4),
      child: Column(
        crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              date == null ? '—' : fmtDate(date),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Result of the shop test: not a ticket status, so it is a plain tinted chip.
class _ShopChip extends StatelessWidget {
  const _ShopChip({required this.ok});
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final col = context.colors.status(ok ? DisplayStatus.delivered : DisplayStatus.toResend);
    return DecoratedBox(
      decoration: BoxDecoration(color: col.bg, borderRadius: BorderRadius.circular(99)),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 9, vertical: 2),
        child: Text(
          ok ? l.shopOk : l.shopKo,
          style: TextStyle(color: col.fg, fontSize: 12, fontWeight: FontWeight.w600, height: 1.6),
        ),
      ),
    );
  }
}
