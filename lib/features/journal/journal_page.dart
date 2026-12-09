import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/admin_delete.dart' show adminDeleteAction;
import '../../core/data/admin_edit.dart' show adminEditAction;
import '../../core/data/customer_edit.dart' show customerUpdateAction;
import '../../core/data/queries.dart';
import '../../core/models/soficlef_docs.dart';
import '../../core/widgets/filter_chips.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDate, ltr;
import '../tickets/widgets/retry_view.dart';
import 'log_row.dart';
import 'log_sentence.dart';
import '../../core/widgets/search_field.dart';

/// Families of actions offered by the "operation" filter.
enum JournalGroup {
  reception([LogAction.receptionCreate, LogAction.customerCreate, customerUpdateAction]),
  soficlef([LogAction.shipmentCreate, LogAction.returnCreate]),
  shop([LogAction.ticketCheck, LogAction.ticketResend, LogAction.ticketReopen, LogAction.ticketCancel, LogAction.ticketUpdate]),
  handover([LogAction.ticketNotify, LogAction.ticketDeliver]),
  accounts([
    LogAction.userCreate,
    LogAction.userUpdate,
    LogAction.userDisable,
    LogAction.userEnable,
    LogAction.userDelete,
    LogAction.authLogin,
  ]),
  edits([adminEditAction]),
  deletions([adminDeleteAction]);

  const JournalGroup(this.actions);
  final List<String> actions;

  String label(AppLocalizations l) => switch (this) {
        JournalGroup.reception => l.jrgReception,
        JournalGroup.soficlef => l.jrgSoficlef,
        JournalGroup.shop => l.jrgShop,
        JournalGroup.handover => l.jrgHandover,
        JournalGroup.accounts => l.jrgAccounts,
        JournalGroup.edits => l.jrgEdits,
        JournalGroup.deletions => l.hdDelete,
      };
}

/// Date presets of the journal; [custom] carries its own range.
enum JournalPeriod { all, today, last7, last30, custom }

/// First and last day (inclusive) of [period] as of [now]; nulls = open.
({DateTime? from, DateTime? to}) periodRange(JournalPeriod period, DateTime now, {DateTimeRange? custom}) {
  final today = DateTime(now.year, now.month, now.day);
  return switch (period) {
    JournalPeriod.all => (from: null, to: null),
    JournalPeriod.today => (from: today, to: today),
    JournalPeriod.last7 => (from: today.subtract(const Duration(days: 6)), to: today),
    JournalPeriod.last30 => (from: today.subtract(const Duration(days: 29)), to: today),
    JournalPeriod.custom => (from: custom?.start, to: custom?.end),
  };
}

/// The activity journal: every logged operation, newest first, filtered by
/// who did it, what kind of operation and when.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});

  static const int pageSize = 50;

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  String? _uid;
  JournalGroup? _group;
  JournalPeriod _period = JournalPeriod.all;
  DateTimeRange? _custom;
  int _limit = JournalPage.pageSize;
  String _q = '';

  void _set(VoidCallback change) => setState(() {
        change();
        _limit = JournalPage.pageSize;
      });

  JournalFilter _filter(DateTime now) {
    final range = periodRange(_period, now, custom: _custom);
    return (
      uid: _uid,
      actions: _group?.actions.join(',') ?? '',
      from: range.from,
      to: range.to,
      limit: _limit,
    );
  }

  String _periodLabel(AppLocalizations l, JournalPeriod p) => switch (p) {
        JournalPeriod.all => l.jrAllDates,
        JournalPeriod.today => l.jrToday,
        JournalPeriod.last7 => l.jr7,
        JournalPeriod.last30 => l.jr30,
        JournalPeriod.custom => _custom == null
            ? l.jrPick
            // Dates are digits: kept left-to-right in both languages.
            : ltr('${fmtDate(_custom!.start)} – ${fmtDate(_custom!.end)}'),
      };

  Future<void> _pickGroup() async {
    final l = AppLocalizations.of(context);
    final picked = await _showOptions<JournalGroup?>(
      context,
      selected: _group,
      options: [
        (value: null, label: l.jrAllActions, key: 'all'),
        for (final g in JournalGroup.values) (value: g, label: g.label(l), key: g.name),
      ],
    );
    if (picked == null || !mounted) return;
    _set(() => _group = picked.value);
  }

  Future<void> _pickPeriod() async {
    final l = AppLocalizations.of(context);
    final picked = await _showOptions<JournalPeriod>(
      context,
      selected: _period,
      options: [
        for (final p in JournalPeriod.values)
          (value: p, label: p == JournalPeriod.custom ? l.jrPick : _periodLabel(l, p), key: p.name),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked.value != JournalPeriod.custom) {
      _set(() => _period = picked.value);
      return;
    }
    final now = ref.read(clockProvider)();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _custom,
    );
    if (range == null || !mounted) return;
    _set(() {
      _custom = range;
      _period = JournalPeriod.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final users = ref.watch(journalUsersProvider).value ?? const [];
    final filter = _filter(ref.watch(clockProvider)());
    final logs = ref.watch(journalProvider(filter));

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.tJournal)),
      body: Column(
        children: [
          SearchField(key: const Key('journal-search'), hint: l.searchJournal, onChanged: (v) => setState(() => _q = v)),
          FilterChipsBar<String?>(
            key: const Key('journal-users'),
            items: [
              (value: null, label: l.allUsers, count: null),
              for (final u in users) (value: u.uid, label: u.displayName, count: null),
            ],
            selected: _uid,
            onSelected: (uid) => _set(() => _uid = uid),
            keyOf: (uid) => uid ?? 'all',
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 6),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _FilterButton(
                    key: const Key('journal-action'),
                    icon: Icons.tune,
                    label: _group?.label(l) ?? l.jrAllActions,
                    active: _group != null,
                    onPressed: _pickGroup,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FilterButton(
                    key: const Key('journal-date'),
                    icon: Icons.event_outlined,
                    label: _periodLabel(l, _period),
                    active: _period != JournalPeriod.all,
                    onPressed: _pickPeriod,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: logs.when(
              // Keep the list on screen while a wider page loads.
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) {
                debugPrint('$e\n$st');
                return RetryView(onRetry: () => ref.invalidate(journalProvider(filter)));
              },
              data: (loaded) {
                // The text search looks in the lines already loaded ("show more" loads further).
                final list = [
                  for (final e in loaded)
                    if (matchesQuery(_q, [e.by.name, e.entityLabel, logSentence(context, e), ...e.data.values.whereType<String>()])) e,
                ];
                if (list.isEmpty && loaded.length < _limit) {
                  return Center(
                    key: const Key('journal-empty'),
                    child: Text(l.none, style: TextStyle(color: c.muted)),
                  );
                }
                final more = loaded.length >= _limit;
                if (list.isEmpty) {
                  return Column(
                    children: [
                      const SizedBox(height: 32),
                      Text(l.none, key: const Key('journal-empty'), style: TextStyle(color: c.muted)),
                      TextButton(
                        key: const Key('journal-more'),
                        onPressed: () => setState(() => _limit += JournalPage.pageSize),
                        child: Text(l.jrMore),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  key: const Key('journal-list'),
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 24),
                  itemCount: list.length + (more ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i < list.length) return LogRow(list[i], key: Key('log-${list[i].id}'));
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(top: 4),
                      child: SizedBox(
                        height: 48,
                        child: TextButton(
                          key: const Key('journal-more'),
                          onPressed: () => setState(() => _limit += JournalPage.pageSize),
                          child: Text(l.jrMore),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A 48 px button showing the current value of one filter.
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: active ? Colors.white : c.ink,
          backgroundColor: active ? c.primary : c.surface,
          side: BorderSide(color: active ? c.primary : c.line),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
        ),
        onPressed: onPressed,
        child: Row(
          children: [
            Icon(icon, size: 17),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 20),
          ],
        ),
      ),
    );
  }
}

typedef _Option<T> = ({T value, String label, String key});

/// A bottom sheet with one tappable line per option. Returns the tapped option
/// (wrapped, so that a null value can be told from a dismissal).
Future<_Option<T>?> _showOptions<T>(
  BuildContext context, {
  required T selected,
  required List<_Option<T>> options,
}) {
  return showModalBottomSheet<_Option<T>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final o in options)
                ListTile(
                  key: Key('option-${o.key}'),
                  minTileHeight: 52,
                  title: Text(o.label),
                  trailing: o.value == selected ? Icon(Icons.check, color: c.action) : null,
                  onTap: () => Navigator.of(sheet).pop(o),
                ),
            ],
          ),
        ),
      );
    },
  );
}
