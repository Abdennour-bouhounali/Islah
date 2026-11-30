import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/communes.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/filter_chips.dart';
import '../../core/widgets/phone_actions.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/retry_view.dart';
import 'handover_actions.dart';
import 'ready_pdf.dart';
import '../../core/widgets/search_field.dart';

/// Filters of the handover list (`RF` in the prototype).
enum ReadyFilter {
  all,
  rep,
  nrep,
  avoir;

  bool matches(Ticket t) => switch (this) {
        ReadyFilter.all => t.status.isHandover,
        ReadyFilter.rep => t.status == TicketStatus.ready || t.status == TicketStatus.exchange,
        ReadyFilter.nrep => t.status == TicketStatus.notRepaired || t.status == TicketStatus.hg,
        ReadyFilter.avoir => t.status == TicketStatus.avoir,
      };
}

/// One customer's order with the devices waiting for them.
typedef ReadyGroup = ({String receptionId, List<Ticket> tickets, DateTime since});

/// When the device came back to the shop (falls back to its last change).
DateTime _backAt(Ticket t) => t.lastCycle?.returnedAt ?? t.updatedAt ?? t.receivedAt;

/// Identifies a commune across wilayas: `16|Bab Ezzouar`.
String communeKey(CustomerSnap c) => '${c.wilaya}|${c.commune}';

/// Groups [tickets] by order, the order waiting the longest first. `since` is
/// the oldest return date of the group.
List<ReadyGroup> groupReady(List<Ticket> tickets) {
  final byReception = <String, List<Ticket>>{};
  for (final t in tickets) {
    byReception.putIfAbsent(t.receptionId, () => []).add(t);
  }
  final groups = <ReadyGroup>[
    for (final e in byReception.entries)
      (
        receptionId: e.key,
        tickets: e.value,
        since: e.value.map(_backAt).reduce((a, b) => a.isBefore(b) ? a : b),
      ),
  ];
  return groups..sort((a, b) => a.since.compareTo(b.since));
}

/// Tab 3: the devices to hand over, grouped by order: one message and one
/// handover per customer.
class ReadyPage extends ConsumerStatefulWidget {
  const ReadyPage({super.key});

  @override
  ConsumerState<ReadyPage> createState() => _ReadyPageState();
}

class _ReadyPageState extends ConsumerState<ReadyPage> {
  ReadyFilter _filter = ReadyFilter.all;
  String _q = '';

  /// Selected communes ([communeKey]); empty = every commune.
  Set<String> _communes = {};
  bool _printing = false;

  /// Name, phone, order or device number, reference.
  bool _matches(Ticket t) =>
      matchesQuery(_q, [t.customer.name, t.customer.phone, t.receptionNumber, t.number, t.productRef]);

  bool _inCommunes(Ticket t) => _communes.isEmpty || _communes.contains(communeKey(t.customer));

  /// The orders shown on screen (and printed).
  List<ReadyGroup> _visible(List<Ticket> tickets) =>
      groupReady(tickets.where((t) => _filter.matches(t) && _matches(t) && _inCommunes(t)).toList());

  String _communeLabel(String key, String lang) {
    final i = key.indexOf('|');
    return communeName(int.tryParse(key.substring(0, i)) ?? 16, key.substring(i + 1), lang);
  }

  List<String> _selectedNames(String lang) => [for (final k in _communes) _communeLabel(k, lang)]..sort();

  Future<void> _pickCommunes(List<Ticket> all) async {
    // Communes of the devices matching the status filter and the search,
    // plus the ones already selected so they can be unticked.
    final counts = <String, int>{for (final k in _communes) k: 0};
    for (final t in all.where((t) => _filter.matches(t) && _matches(t))) {
      final k = communeKey(t.customer);
      counts[k] = (counts[k] ?? 0) + 1;
    }
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CommuneSheet(counts: counts, selected: _communes, labelOf: _communeLabel),
    );
    if (picked != null && mounted) setState(() => _communes = picked);
  }

  Future<void> _print(List<ReadyGroup> groups) async {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final messenger = ScaffoldMessenger.of(context);
    final now = ref.read(clockProvider)();
    final names = _selectedNames(lang);
    setState(() => _printing = true);
    try {
      final assets = await loadReadyPdfAssets();
      await Printing.layoutPdf(
        name: 'islah-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}',
        onLayout: (_) => buildReadyPdf(groups: groups, l: l, lang: lang, now: now, communes: names, assets: assets),
      );
    } catch (e, st) {
      debugPrint('$e\n$st');
      messenger.showSnackBar(SnackBar(content: Text(l.errGeneric)));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final async = ref.watch(handoverTicketsProvider);
    final lateAfter =
        (ref.watch(alertThresholdsProvider).value ?? defaultAlertThresholds).uncollectedAfterDays;
    final now = ref.watch(clockProvider)();
    final all = async.value ?? const <Ticket>[];
    final lang = Localizations.localeOf(context).languageCode;
    final visible = _visible(all);
    String label(ReadyFilter f) => switch (f) {
          ReadyFilter.all => l.fAll,
          ReadyFilter.rep => l.fRep,
          ReadyFilter.nrep => l.fNrep,
          ReadyFilter.avoir => l.fAvoir,
        };

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.tReady)),
      body: Column(
        children: [
          SearchField(key: const Key('ready-search'), hint: l.search, onChanged: (v) => setState(() => _q = v)),
          FilterChipsBar<ReadyFilter>(
            key: const Key('ready-chips'),
            items: [
              for (final f in ReadyFilter.values)
                (value: f, label: label(f), count: async.hasValue ? all.where((t) => f.matches(t) && _inCommunes(t)).length : null),
            ],
            selected: _filter,
            onSelected: (f) => setState(() => _filter = f),
            keyOf: (f) => f.name,
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const Key('ready-communes'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _communes.isEmpty ? c.ink : c.primary,
                        backgroundColor: c.surface,
                        side: BorderSide(color: _communes.isEmpty ? c.line : c.primary),
                        alignment: AlignmentDirectional.centerStart,
                      ),
                      onPressed: async.hasValue ? () => _pickCommunes(all) : null,
                      icon: const Icon(Icons.location_on_outlined, size: 18),
                      label: Text(
                        switch (_communes.length) {
                          0 => l.comAll,
                          1 => _selectedNames(lang).first,
                          final n => l.comsN('$n'),
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('ready-print'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.primary,
                      backgroundColor: c.surface,
                      side: BorderSide(color: c.line),
                    ),
                    onPressed: _printing || visible.isEmpty ? null : () => _print(visible),
                    icon: _printing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.print_outlined, size: 18),
                    label: Text(l.printList),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) {
                debugPrint('$e\n$st');
                return RetryView(onRetry: () => ref.invalidate(activeTicketsProvider));
              },
              data: (_) {
                final groups = visible;
                if (groups.isEmpty) {
                  return Center(
                    key: const Key('ready-empty'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.back_hand_outlined, size: 32, color: c.muted),
                        const SizedBox(height: 8),
                        Text(l.none, style: TextStyle(color: c.muted)),
                      ],
                    ),
                  );
                }
                return ListView.builder(
                  key: const Key('ready-list'),
                  // Room for the docked "new reception" button.
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 96),
                  itemCount: groups.length,
                  itemBuilder: (_, i) => _GroupCard(
                    key: Key('ready-${groups[i].receptionId}'),
                    group: groups[i],
                    waitingDays: daysBetween(groups[i].since, now),
                    lateAfterDays: lateAfter,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => String.fromCharCode(p.runes.first)).join();
}

/// One order (`.rc`): customer, its waiting devices, how long, and the three actions.
class _GroupCard extends StatelessWidget {
  const _GroupCard({super.key, required this.group, required this.waitingDays, required this.lateAfterDays});

  final ReadyGroup group;
  final int waitingDays;
  final int lateAfterDays;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final lang = Localizations.localeOf(context).languageCode;
    final tickets = group.tickets;
    final first = tickets.first;
    final CustomerSnap cust = first.customer;
    final allNotified = tickets.every((t) => t.notifiedAt != null);
    final late = waitingDays > lateAfterDays;
    final metaColor = late ? c.accent : c.muted;
    final commune = communeName(cust.wilaya, cust.commune, lang);
    final messenger = ScaffoldMessenger.of(context);

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('ready-head-${group.receptionId}'),
            onTap: () => context.push(Routes.reception(group.receptionId)),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: c.surface2,
                    child: Text(
                      _initials(cust.name),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primary),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                cust.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (allNotified) ...[
                              const SizedBox(width: 6),
                              _Tag(
                                key: Key('ready-notified-${group.receptionId}'),
                                text: l.notified,
                                color: c.status(DisplayStatus.delivered),
                              ),
                            ],
                          ],
                        ),
                        Row(
                          children: [
                            RefText(first.receptionNumber, style: TextStyle(fontSize: 12, color: c.muted)),
                            if (commune.isNotEmpty)
                              Flexible(
                                child: Text(
                                  ' · $commune',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: c.muted),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _Count(tickets.length),
                ],
              ),
            ),
          ),
          for (final t in tickets) _UnitLine(ticket: t),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
            child: Row(
              children: [
                Icon(Icons.call_outlined, size: 14, color: metaColor),
                const SizedBox(width: 4),
                RefText(formatPhone(cust.phone), style: TextStyle(fontSize: 12, color: metaColor)),
                Text(' · ', style: TextStyle(fontSize: 12, color: metaColor)),
                Icon(Icons.schedule, size: 14, color: metaColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    l.waiting(l.durDays(waitingDays)),
                    key: Key('ready-wait-${group.receptionId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: metaColor,
                      fontWeight: late ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: _SmallBtn(
                    key: Key('ready-call-${group.receptionId}'),
                    icon: Icons.call_outlined,
                    label: l.aCall,
                    onPressed: () async {
                      final digits = latinDigits(cust.phone).replaceAll(RegExp(r'\D'), '');
                      final ok = await launchExternal(Uri(scheme: 'tel', path: digits));
                      if (!ok) messenger.showSnackBar(SnackBar(content: Text(l.errGeneric)));
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _SmallBtn(
                    key: Key('ready-notify-${group.receptionId}'),
                    icon: Icons.chat_bubble_outline,
                    label: l.aNotify,
                    color: cust.hasWhatsapp ? c.whatsapp : null,
                    onPressed: () => notifyCustomer(context, tickets),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: Key('ready-deliver-${group.receptionId}'),
                      style: FilledButton.styleFrom(padding: const EdgeInsetsDirectional.symmetric(horizontal: 6)),
                      onPressed: () => deliverTickets(context, tickets),
                      child: FittedBox(child: Text(l.aDeliverN('${tickets.length}'))),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One waiting device (`.ul`): reference, its index, "not tested" and the status.
class _UnitLine extends StatelessWidget {
  const _UnitLine({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final t = ticket;
    final untested = t.status == TicketStatus.ready && t.shopCheck != 'ok';
    return InkWell(
      key: Key('ready-unit-${t.id}'),
      onTap: () => context.push(Routes.ticket(t.id)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(border: BorderDirectional(top: BorderSide(color: c.line))),
        child: Row(
          children: [
            Flexible(child: RefText(t.productRef)),
            const SizedBox(width: 6),
            RefText('-${t.index}', style: TextStyle(fontSize: 12.5, color: c.muted)),
            if (untested) ...[
              const SizedBox(width: 6),
              _Tag(text: l.untested, color: c.status(DisplayStatus.toResend)),
            ],
            const Spacer(),
            StatusPill(t.display),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({super.key, required this.text, required this.color});
  final String text;
  final StatusColor color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: color.bg, borderRadius: BorderRadius.circular(7)),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 2),
          child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color.fg)),
        ),
      );
}

class _Count extends StatelessWidget {
  const _Count(this.n);
  final int n;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(9)),
      child: Text(
        '$n',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primary),
      ),
    );
  }
}

class _SmallBtn extends StatelessWidget {
  const _SmallBtn({super.key, required this.icon, required this.label, required this.onPressed, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.colors.primary;
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: BorderSide(color: color ?? context.colors.line),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
        ),
        onPressed: onPressed,
        child: FittedBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(icon, size: 16), const SizedBox(width: 4), Text(label)],
          ),
        ),
      ),
    );
  }
}

/// Multi-select of the communes that have devices waiting, grouped by wilaya.
/// Pops the new selection, or nothing when dismissed.
class _CommuneSheet extends StatefulWidget {
  const _CommuneSheet({required this.counts, required this.selected, required this.labelOf});

  /// Devices per [communeKey].
  final Map<String, int> counts;
  final Set<String> selected;
  final String Function(String key, String lang) labelOf;

  @override
  State<_CommuneSheet> createState() => _CommuneSheetState();
}

class _CommuneSheetState extends State<_CommuneSheet> {
  late final Set<String> _sel = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final lang = Localizations.localeOf(context).languageCode;
    int wilayaOf(String k) => int.tryParse(k.substring(0, k.indexOf('|'))) ?? 16;
    final keys = widget.counts.keys.toList()
      ..sort((a, b) {
        final w = wilayaOf(a).compareTo(wilayaOf(b));
        return w != 0 ? w : widget.labelOf(a, lang).compareTo(widget.labelOf(b, lang));
      });
    final wilayas = <int>{for (final k in keys) wilayaOf(k)}.toList();
    String wilayaName(int w) => switch (w) {
      35 => l.wilaya35,
      _ => l.wilaya16,
    };

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(l.fCom, style: Theme.of(context).textTheme.titleMedium)),
                  TextButton(
                    key: const Key('communes-clear'),
                    onPressed: _sel.isEmpty ? null : () => setState(_sel.clear),
                    child: Text(l.comClear),
                  ),
                ],
              ),
            ),
            Flexible(
              child: keys.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l.none,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.muted),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final w in wilayas) ...[
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 2),
                            child: Text(
                              wilayaName(w),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted),
                            ),
                          ),
                          for (final k in keys.where((k) => wilayaOf(k) == w))
                            CheckboxListTile(
                              key: Key('commune-$k'),
                              value: _sel.contains(k),
                              onChanged: (v) => setState(() => v == true ? _sel.add(k) : _sel.remove(k)),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(widget.labelOf(k, lang)),
                              secondary: Text(
                                '${widget.counts[k]}',
                                style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 16),
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  key: const Key('communes-apply'),
                  onPressed: () => Navigator.of(context).pop(_sel),
                  child: Text(_sel.isEmpty ? l.comAll : '${l.comApply} (${_sel.length})'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
