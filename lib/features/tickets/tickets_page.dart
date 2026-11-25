import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../app/theme.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import 'widgets/reception_row.dart';
import 'widgets/retry_view.dart';
import 'widgets/ticket_row.dart';

/// Chips in the prototype's `CHIPS` order, without `cancelled`. `null` = all.
const List<DisplayStatus?> ticketChips = [
  null,
  DisplayStatus.received,
  DisplayStatus.toResend,
  DisplayStatus.atSoficlef,
  DisplayStatus.missing,
  DisplayStatus.ready,
  DisplayStatus.exchange,
  DisplayStatus.notRepaired,
  DisplayStatus.hg,
  DisplayStatus.avoir,
  DisplayStatus.delivered,
];

const int _pageSize = 30;

/// Paging stops here: more reads would burn the daily quota. Refine the search instead.
const int maxListLimit = 150;
const Duration _debounce = Duration(milliseconds: 300);

/// Tab 2: search, status chips and the device list, by device or by reception.
class TicketsPage extends ConsumerStatefulWidget {
  const TicketsPage({super.key, this.initialStatus});

  final DisplayStatus? initialStatus;

  @override
  ConsumerState<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends ConsumerState<TicketsPage> {
  final _controller = TextEditingController();
  Timer? _timer;
  late DisplayStatus? _status = widget.initialStatus;
  bool _byReception = false;
  String _search = '';
  int _limit = _pageSize;

  // Last data shown, kept while a larger `limit` loads so the list does not flash.
  List<Ticket> _ticketCache = const [];
  List<Reception> _receptionCache = const [];

  @override
  void didUpdateWidget(TicketsPage old) {
    super.didUpdateWidget(old);
    // Compare with what is shown, not with the old widget: Home -> "received",
    // chip "ready", back, Home -> "received" must apply again.
    if (widget.initialStatus != null && widget.initialStatus != _status) {
      _setStatus(widget.initialStatus);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _resetPaging() {
    _limit = _pageSize;
    _ticketCache = const [];
    _receptionCache = const [];
  }

  void _setStatus(DisplayStatus? s) => setState(() {
    _status = s;
    _resetPaging();
  });

  void _onSearch(String v) {
    _timer?.cancel();
    _timer = Timer(_debounce, () {
      if (!mounted) return;
      setState(() {
        _search = v;
        _resetPaging();
      });
    });
  }

  void _more() {
    if (_limit >= maxListLimit) return;
    setState(() => _limit = (_limit + _pageSize).clamp(0, maxListLimit));
  }

  bool get _filtered => _status != null || _search.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final counts = ref.watch(statusCountsProvider).value;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.navTickets)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
            child: Column(
              children: [
                _ViewToggle(
                  byReception: _byReception,
                  onChanged: (v) => setState(() {
                    _byReception = v;
                    _resetPaging();
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('tickets-search'),
                  controller: _controller,
                  onChanged: _onSearch,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l.search,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          _Chips(selected: _status, counts: counts, onSelected: _setStatus),
          Expanded(
            child: _byReception
                ? _receptionList(context)
                : _ticketList(context),
          ),
        ],
      ),
    );
  }

  Widget _ticketList(BuildContext context) {
    final async = ref.watch(
      ticketListProvider((status: _status, search: _search, limit: _limit)),
    );
    final list = async.value ?? _ticketCache;
    if (async.hasValue) _ticketCache = async.value!;
    return _ListBody(
      loading: async.isLoading && !async.hasValue && list.isEmpty,
      error: async.hasError && list.isEmpty ? async.error : null,
      onRetry: () => ref.invalidate(ticketListProvider),
      itemCount: list.length,
      hasMore: async.hasValue && list.length >= _limit && _limit < maxListLimit,
      capped: async.hasValue && list.length >= _limit && _limit >= maxListLimit,
      onMore: _more,
      itemBuilder: (_, i) => TicketRow(list[i], key: ValueKey(list[i].id)),
    );
  }

  Widget _receptionList(BuildContext context) {
    if (!_filtered) {
      final async = ref.watch(receptionListProvider(_limit));
      final list = async.value ?? _receptionCache;
      if (async.hasValue) _receptionCache = async.value!;
      return _ListBody(
        loading: async.isLoading && !async.hasValue && list.isEmpty,
        error: async.hasError && list.isEmpty ? async.error : null,
        onRetry: () => ref.invalidate(receptionListProvider),
        itemCount: list.length,
        hasMore:
            async.hasValue && list.length >= _limit && _limit < maxListLimit,
        capped:
            async.hasValue && list.length >= _limit && _limit >= maxListLimit,
        onMore: _more,
        itemBuilder: (_, i) => ReceptionRow(list[i], key: ValueKey(list[i].id)),
      );
    }
    // Search or status filter: group the matching tickets by reception.
    final async = ref.watch(
      ticketListProvider((status: _status, search: _search, limit: _limit)),
    );
    final tickets = async.value ?? _ticketCache;
    if (async.hasValue) _ticketCache = async.value!;
    final ids = <String>[];
    for (final t in tickets) {
      if (!ids.contains(t.receptionId)) ids.add(t.receptionId);
    }
    final rec = ids.isEmpty
        ? null
        : ref.watch(_receptionsByIdsProvider(receptionIdsKey(ids)));
    if (rec != null && rec.hasValue) _receptionCache = rec.value!;
    // Receptions are shown in the order of their newest ticket; missing documents are skipped.
    final byId = {for (final r in _receptionCache) r.id: r};
    final shown = [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
    final waiting =
        async.isLoading && !async.hasValue && tickets.isEmpty ||
        (rec != null && rec.isLoading && shown.isEmpty);
    return _ListBody(
      loading: waiting,
      error: async.hasError && tickets.isEmpty
          ? async.error
          : (rec != null && rec.hasError && shown.isEmpty ? rec.error : null),
      onRetry: () {
        ref.invalidate(ticketListProvider);
        ref.invalidate(_receptionsByIdsProvider);
      },
      itemCount: shown.length,
      hasMore:
          async.hasValue && tickets.length >= _limit && _limit < maxListLimit,
      capped:
          async.hasValue && tickets.length >= _limit && _limit >= maxListLimit,
      onMore: _more,
      itemBuilder: (_, i) => ReceptionRow(shown[i], key: ValueKey(shown[i].id)),
    );
  }
}

/// Stable provider key for a set of reception ids.
String receptionIdsKey(Iterable<String> ids) =>
    (ids.toSet().toList()..sort()).join(',');

/// Receptions with the given ids (comma-joined, see [receptionIdsKey]): one-shot reads, 30 ids
/// per query (`whereIn` limit). Ids without a document are simply absent.
final _receptionsByIdsProvider = FutureProvider.autoDispose
    .family<List<Reception>, String>((ref, key) async {
      final ids = key.isEmpty ? const <String>[] : key.split(',');
      final col = ref.watch(firestoreProvider).collection(Col.receptions);
      final out = <Reception>[];
      for (var i = 0; i < ids.length; i += 30) {
        final chunk = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
        final snap = await col
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final d in snap.docs) {
          out.add(Reception.fromMap(d.id, d.data()));
        }
      }
      return out;
    });

class _ListBody extends StatelessWidget {
  const _ListBody({
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.itemCount,
    required this.hasMore,
    this.capped = false,
    required this.onMore,
    required this.itemBuilder,
  });

  final bool loading;
  final Object? error;
  final VoidCallback onRetry;
  final int itemCount;
  final bool hasMore;

  /// The paging limit is reached: show a "refine your search" hint after the last row.
  final bool capped;
  final VoidCallback onMore;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    if (error != null) return RetryView(onRetry: onRetry);
    if (loading) {
      return ListView.builder(
        key: const Key('skeleton'),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
        itemCount: 5,
        itemBuilder: (_, _) => Container(
          height: 72,
          margin: const EdgeInsetsDirectional.only(bottom: 8),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    }
    if (itemCount == 0) {
      return Center(
        key: const Key('empty'),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search, size: 30, color: c.muted),
              const SizedBox(height: 8),
              Text(l.none, style: TextStyle(color: c.muted, fontSize: 13.5)),
            ],
          ),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (hasMore && n.metrics.extentAfter < 300) onMore();
        return false;
      },
      child: ListView.builder(
        key: const Key('tickets-list'),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
        itemCount: itemCount + (capped ? 1 : 0),
        itemBuilder: (context, i) => i < itemCount
            ? itemBuilder(context, i)
            : Padding(
                padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
                child: Text(
                  l.listCapped(maxListLimit),
                  key: const Key('list-capped'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
              ),
      ),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.byReception, required this.onChanged});
  final bool byReception;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: false,
            label: Text(l.vUnits, key: const Key('view-units')),
          ),
          ButtonSegment(
            value: true,
            label: Text(l.vRcps, key: const Key('view-rcps')),
          ),
        ],
        selected: {byReception},
        onSelectionChanged: (s) => onChanged(s.first),
      ),
    );
  }
}

String _label(AppLocalizations l, DisplayStatus? s) => switch (s) {
  null => l.fAll,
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

class _Chips extends StatelessWidget {
  const _Chips({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });
  final DisplayStatus? selected;
  final Map<DisplayStatus, int>? counts;
  final ValueChanged<DisplayStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    int? countOf(DisplayStatus? s) => counts == null
        ? null
        : (s == null
              ? counts!.values.fold<int>(0, (a, b) => a + b)
              : counts![s] ?? 0);
    return SizedBox(
      height: 56,
      child: ListView.separated(
        key: const Key('tickets-chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        itemCount: ticketChips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final s = ticketChips[i];
          final on = s == selected;
          final n = countOf(s);
          return ChoiceChip(
            key: Key('chip-${s?.name ?? 'all'}'),
            selected: on,
            showCheckmark: false,
            onSelected: (_) => onSelected(s),
            label: Text(n == null ? _label(l, s) : '${_label(l, s)} $n'),
            labelStyle: TextStyle(
              color: on ? Colors.white : c.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
            selectedColor: c.primary,
            backgroundColor: c.surface,
            side: BorderSide(color: on ? c.primary : c.line),
            shape: const StadiumBorder(),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          );
        },
      ),
    );
  }
}
