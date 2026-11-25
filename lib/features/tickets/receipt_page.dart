import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/queries.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart' show DisplayStatus;
import '../../core/widgets/phone_actions.dart';
import '../../core/widgets/ref_text.dart';
import 'widgets/cycle_card.dart' show fmtDate;

/// Opens a URL outside the app. Overridable in tests.
final receiptLauncherProvider = Provider<Future<bool> Function(Uri)>(
  (ref) => (uri) => launchExternal(uri),
);

class ReceiptPage extends ConsumerWidget {
  const ReceiptPage({super.key, required this.receptionId});

  final String receptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final reception = ref.watch(receptionProvider(receptionId));
    final tickets = ref.watch(receptionTicketsProvider(receptionId));
    final r = reception.value;

    Widget body;
    Widget? bottom;
    if (r == null) {
      body = Center(
        child: reception.isLoading ? const CircularProgressIndicator() : Text(t.none),
      );
    } else {
      final groups = <String, List<Ticket>>{};
      for (final tk in tickets.value ?? const <Ticket>[]) {
        groups.putIfAbsent(tk.productRef, () => []).add(tk);
      }
      body = ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 24, 14, 24),
        children: [
          Center(
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(color: c.status(DisplayStatus.delivered).bg, shape: BoxShape.circle),
              child: Icon(Icons.check, size: 30, color: c.status(DisplayStatus.delivered).fg),
            ),
          ),
          const SizedBox(height: 10),
          Text(t.doneH, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 18),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.accent, width: 1.5),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                KeyedSubtree(
                  key: const Key('reception-number'),
                  child: RefText(r.number, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, height: 1.1)),
                ),
                const SizedBox(height: 4),
                Text(
                  '${r.customer.name} · ${r.unitCount}',
                  key: const Key('receipt-customer'),
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.sell_outlined, size: 16, color: c.accent),
            const SizedBox(width: 6),
            Flexible(child: Text(t.doneTag, style: TextStyle(fontSize: 13, color: c.muted))),
          ]),
          const SizedBox(height: 10),
          Center(
            child: Text(
              t.rcpTagHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          ),
          const SizedBox(height: 14),
          if (tickets.isLoading && groups.isEmpty) const Center(child: CircularProgressIndicator()),
          for (final e in groups.entries) _Group(ref: e.key, tickets: e.value),
        ],
      );

      final wa = r.customer.hasWhatsapp;
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wa) ...[
            FilledButton.icon(
              key: const Key('send-whatsapp'),
              style: FilledButton.styleFrom(backgroundColor: c.whatsapp),
              onPressed: () async {
                final lines = [for (final l in r.lines) '• ${l.ref} ×${l.qty}'].join('\n');
                final msg = t.receiptMsg(r.customer.name, fmtDate(r.createdAt), r.number, lines);
                final messenger = ScaffoldMessenger.of(context);
                final failed = t.errGeneric;
                var ok = false;
                try {
                  ok = await ref.read(receiptLauncherProvider)(whatsappUri(r.customer.phone, text: msg));
                } catch (e, st) {
                  debugPrint('$e\n$st');
                }
                if (!ok) messenger.showSnackBar(SnackBar(content: Text(failed)));
              },
              icon: const Icon(Icons.chat_outlined, size: 18),
              label: Text(t.waReceipt),
            ),
            const SizedBox(height: 8),
          ],
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('new-reception'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => context.pushReplacement(Routes.receptionNew),
                icon: const Icon(Icons.add, size: 18),
                label: Text(t.newRcp),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                key: const Key('done'),
                onPressed: () => context.go(Routes.home),
                child: Text(t.doneBtn),
              ),
            ),
          ]),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.tDone)),
      body: Column(children: [
        Expanded(child: body),
        if (bottom != null)
          SafeArea(
            top: false,
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
              child: Padding(padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 12), child: bottom),
            ),
          ),
      ]),
    );
  }
}

/// "DCD-771 × 5 → -1 … -5" followed by one tappable number per ticket.
class _Group extends StatelessWidget {
  const _Group({required this.ref, required this.tickets});
  final String ref;
  final List<Ticket> tickets;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = tickets.first.index;
    final last = tickets.last.index;
    final range = tickets.length == 1 ? '-$first' : '-$first … -$last';
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 14),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          RefText(ref, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          RefText('× ${tickets.length} → $range', key: Key('group-summary-$ref'), style: TextStyle(fontSize: 13, color: c.muted)),
        ]),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          for (final tk in tickets)
            InkWell(
              key: Key('ticket-${tk.id}'),
              borderRadius: BorderRadius.circular(6),
              onTap: () => context.push(Routes.ticket(tk.id)),
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: c.accent),
                ),
                child: RefText(tk.number, style: const TextStyle(fontSize: 12.5)),
              ),
            ),
        ]),
      ]),
    );
  }
}
