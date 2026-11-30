import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/data/search_index.dart';
import '../../core/models/soficlef_docs.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/bottom_action.dart';
import '../../core/widgets/photo_strip.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/search_field.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/wizard_scaffold.dart';
import 'return_controller.dart';
import 'widgets/agent_picker.dart';
import 'widgets/date_picker.dart';
import 'widgets/input_formatters.dart';
import 'widgets/wizard_footer.dart';
import 'widgets/verdict_buttons.dart';

/// Whether [t] matches every word typed in the device search: ticket and
/// reception numbers, customer name / phone / commune, product reference, bon
/// and fault. Words may come in any order; dashes and spaces are optional.
bool matchesDeviceSearch(Ticket t, String query) {
  final words = normalize(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  String bare(String s) => s.replaceAll(RegExp(r'[\s\-_./]'), '');
  final fields = [
    t.number,
    t.receptionNumber,
    t.customer.name,
    t.customer.commune,
    t.productRef,
    t.currentBon ?? '',
    t.fault ?? '',
  ].map(normalize).toList();
  final hay = [...fields, ...fields.map(bare), normalizePhone(t.customer.phone)].join('\n');
  return words.every((w) => hay.contains(w) || hay.contains(bare(w)));
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "Return from SOFICLEF": document, devices, summary. [bonNumber] pre-selects a bon in step 1.
class ReturnWizard extends ConsumerStatefulWidget {
  const ReturnWizard({super.key, this.bonNumber});
  final String? bonNumber;

  @override
  ConsumerState<ReturnWizard> createState() => _ReturnWizardState();
}

class _ReturnWizardState extends ConsumerState<ReturnWizard> {
  late final TextEditingController _doc = TextEditingController();
  final TextEditingController _search = TextEditingController();
  bool _leaving = false;

  ReturnController get _ctl =>
      ref.read(returnControllerProvider(widget.bonNumber).notifier);

  @override
  void dispose() {
    _doc.dispose();
    _search.dispose();
    super.dispose();
  }

  List<Ticket> _devices(ReturnState s) {
    final all =
        ref
            .watch(
              ticketsInStatusesProvider(statusesKey([TicketStatus.atSoficlef])),
            )
            .value ??
        const [];
    return [
      for (final t in all)
        if (t.status == TicketStatus.atSoficlef &&
            t.currentBon != null &&
            s.bons.contains(t.currentBon))
          t,
    ];
  }

  Future<void> _confirmLeave() async {
    final leave = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.of(sheet).leaveRet,
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(AppLocalizations.of(sheet).leaveLost),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('leave-confirm'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(sheet).colorScheme.error,
                  ),
                  onPressed: () => Navigator.of(sheet).pop(true),
                  child: Text(AppLocalizations.of(sheet).leaveQuit),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(
                  key: const Key('leave-stay'),
                  onPressed: () => Navigator.of(sheet).pop(false),
                  child: Text(AppLocalizations.of(sheet).leaveStay),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (leave == true && mounted) {
      setState(() => _leaving = true);
      // pop(), not maybePop(): PopScope still has the old canPop (false) until
      // the next frame, so maybePop() would ask for confirmation a second time.
      Navigator.of(context).pop();
    }
  }

  Future<void> _submit(List<Ticket> devices) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final l = AppLocalizations.of(context);
    final res = await _ctl.submit(devices);
    if (res == null || !mounted) return;
    final label = res.doc.docNumber.isEmpty ? res.doc.id : res.doc.docNumber;
    final sum = l.retSum(
      l.sumReceived(res.received),
      l.sumMissing(res.missing),
    );
    final resent = res.resent > 0 ? ' · ${l.sumResent(res.resent)}' : '';
    messenger.showSnackBar(SnackBar(content: Text('${l.retOk(label)} · $sum$resent')));
    if (res.resendFailedBon case final bon?) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.rsFail(bon)),
          duration: const Duration(seconds: 8),
        ),
      );
    }
    setState(() => _leaving = true);
    if (widget.bonNumber != null && router.canPop()) {
      // Opened from the bon page, which is still underneath: go back to it.
      router.pop();
    } else {
      router.go(
        widget.bonNumber != null
            ? Routes.shipment(widget.bonNumber!)
            : Routes.tickets,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(returnControllerProvider(widget.bonNumber));
    final devices = _devices(s);
    final ctl = _ctl;

    // Step 2 is the long device list: given as slivers so the groups build lazily.
    final Widget? body = switch (s.step) {
      1 => _Step1(state: s, ctl: ctl, doc: _doc, bonNumber: widget.bonNumber),
      2 => null,
      _ => _Step3(state: s, devices: devices),
    };

    final Widget bottom;
    if (s.step == 1) {
      bottom = BottomAction(
        key: const Key('next'),
        label: l.next,
        onPressed: () => ctl.next(devices),
      );
    } else {
      final back = OutlinedButton(
        key: const Key('prev'),
        onPressed: s.busy ? null : ctl.prev,
        child: Text(l.prev),
      );
      bottom = WizardFooter(
        back: back,
        main: s.step == 2
            ? BottomAction(
                key: const Key('next'),
                label: l.next,
                onPressed: () => ctl.next(devices),
              )
            : BottomAction(
                key: const Key('confirm'),
                label: l.confirmRet,
                icon: Icons.check,
                busy: s.busy,
                onPressed:
                    (ctl.selectedUnits(devices).isEmpty && s.unmatched.isEmpty)
                    ? null
                    : () => _submit(devices),
              ),
      );
    }

    return PopScope(
      // Never leave while the save is in flight: the user must see its outcome.
      canPop: !s.busy && (!s.dirty || _leaving),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !s.busy) _confirmLeave();
      },
      child: WizardScaffold(
        title: l.tRet,
        step: s.step,
        stepLabels: [l.rs1, l.rs2, l.rs3],
        body: body == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body,
                  _Problems(state: s),
                ],
              ),
        slivers: body == null
            ? [
                _Step2(
                  state: s,
                  ctl: ctl,
                  devices: devices,
                  search: _search,
                  onSearch: () => setState(() {}),
                ),
                SliverToBoxAdapter(child: _Problems(state: s)),
              ]
            : null,
        bottom: bottom,
      ),
    );
  }
}

class _Problems extends StatelessWidget {
  const _Problems({required this.state});
  final ReturnState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = switch ((state.issue, state.failure)) {
      (ReturnIssue.bons, _) => l.errBons,
      (ReturnIssue.agent, _) => l.errAgent,
      (ReturnIssue.units, _) => l.errUnits,
      (_, ReturnFailure.stale) => l.errStaleList,
      (_, ReturnFailure.network) => l.errNetwork,
      (_, ReturnFailure.generic) => l.errGeneric,
      (_, ReturnFailure.duplicateBon) => l.errDupBon(state.failedBon ?? ''),
      _ => null,
    };
    if (text == null) return const SizedBox.shrink();
    final err = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: err),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              key: const Key('problem'),
              style: TextStyle(color: err, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- step 1

class _Step1 extends ConsumerStatefulWidget {
  const _Step1({
    required this.state,
    required this.ctl,
    required this.doc,
    required this.bonNumber,
  });
  final ReturnState state;
  final ReturnController ctl;
  final TextEditingController doc;
  final String? bonNumber;

  @override
  ConsumerState<_Step1> createState() => _Step1State();
}

class _Step1State extends ConsumerState<_Step1> {
  bool _photoBusy = false;
  String _bonQuery = '';
  ReturnState get state => widget.state;
  ReturnController get ctl => widget.ctl;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = await showLatinDigitsDatePicker(
      context: context,
      initialDate: state.date,
      firstDate: DateTime(today.year - 2),
      lastDate: today,
    );
    if (d != null) ctl.setDate(d);
  }

  Future<void> _scan() async {
    if (_photoBusy) return;
    final bytes = await pickPhotos(
      context: context,
      store: ref.read(photoStoreProvider),
      limit: maxPhotos - state.scans.length,
      setBusy: (b) {
        if (mounted) setState(() => _photoBusy = b);
      },
    );
    if (bytes.isNotEmpty && mounted) ctl.addScans(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final bons = ref.watch(shipmentListProvider(true));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Label(l.fDoc),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            key: const Key('doc-number'),
            controller: widget.doc,
            keyboardType: TextInputType.number,
            inputFormatters: latinDigitsOnlyConvert,
            style: const TextStyle(
              fontFamily: AppTheme.mono,
              fontFamilyFallback: AppTheme.monoFallback,
            ),
            decoration: const InputDecoration(hintText: '034196'),
            onChanged: ctl.setDocNumber,
          ),
        ),
        const SizedBox(height: 12),
        _Label(l.fDate),
        OutlinedButton.icon(
          key: const Key('date'),
          onPressed: () => _pickDate(context),
          icon: const Icon(Icons.event, size: 18),
          label: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(_ymd(state.date)),
          ),
        ),
        const SizedBox(height: 12),
        _Label(l.fAgent),
        SoficlefAgentPicker(
          value: state.agent,
          onChanged: ctl.setAgent,
          hasError: state.issue == ReturnIssue.agent,
        ),
        const SizedBox(height: 12),
        _Label('${l.fBons} *'),
        bons.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(8),
            child: LinearProgressIndicator(),
          ),
          error: (_, _) => Text(l.errGeneric),
          data: (list) => list.isEmpty
              ? Text(l.none, style: TextStyle(color: c.muted))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (list.length > 4)
                      SearchField(
                        key: const Key('bon-search'),
                        hint: l.searchBon,
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        onChanged: (v) => setState(() => _bonQuery = v),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final sh in list)
                          // A selected bon always stays visible.
                          if (state.bons.contains(sh.bonNumber) ||
                              matchesQuery(_bonQuery, [
                                sh.bonNumber,
                                sh.agent.fullName,
                                sh.agent.phone,
                              ]))
                            FilterChip(
                              key: Key('bon-${sh.bonNumber}'),
                              selected: state.bons.contains(sh.bonNumber),
                              showCheckmark: false,
                              selectedColor: c.primary,
                              labelStyle: TextStyle(
                                color: state.bons.contains(sh.bonNumber)
                                    ? Colors.white
                                    : c.ink,
                                fontWeight: FontWeight.w500,
                              ),
                              label: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  'N° ${sh.bonNumber}  ${sh.returnedCount}/${sh.unitCount}',
                                ),
                              ),
                              onSelected: (_) => ctl.toggleBon(sh.bonNumber),
                            ),
                      ],
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          key: const Key('scan'),
          onPressed: _photoBusy || state.scans.length >= maxPhotos
              ? null
              : _scan,
          icon: _photoBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : Icon(
                  state.scans.isNotEmpty
                      ? Icons.check
                      : Icons.photo_camera_outlined,
                  size: 18,
                ),
          label: Text(
            state.scans.isNotEmpty
                ? '${l.scanOk} (${state.scans.length})'
                : l.scan,
          ),
        ),
        if (state.scans.isNotEmpty) ...[
          const SizedBox(height: 10),
          PhotoStrip(
            keyPrefix: 'scan',
            photos: state.scans,
            busy: _photoBusy,
            onAdd: _scan,
            onRemove: ctl.removeScan,
          ),
        ],
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: 5),
    child: Text(text, style: Theme.of(context).inputDecorationTheme.labelStyle),
  );
}

// ---------------------------------------------------------------- step 2

/// Step 2 as a sliver ([WizardScaffold.slivers]): the device groups are built lazily.
class _Step2 extends StatelessWidget {
  const _Step2({
    required this.state,
    required this.ctl,
    required this.devices,
    required this.search,
    required this.onSearch,
  });
  final ReturnState state;
  final ReturnController ctl;
  final List<Ticket> devices;
  final TextEditingController search;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final query = search.text.trim();
    final shown = [
      for (final t in devices)
        if (matchesDeviceSearch(t, query)) t,
    ];
    final groups = <String, List<Ticket>>{};
    for (final t in shown) {
      (groups[t.productRef] ??= []).add(t);
    }
    final untouched = devices
        .where((t) => state.choiceOf(t.id).verdict == null)
        .length;

    final groupList = groups.entries.toList();

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.rtHelp, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  l.vleg,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('device-search'),
                controller: search,
                onChanged: (_) => onSearch(),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l.rtSearch,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          key: const Key('device-search-clear'),
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            search.clear();
                            onSearch();
                          },
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    query.isEmpty ? '${devices.length}' : '${shown.length} / ${devices.length}',
                    key: const Key('device-count'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton(
                    key: const Key('all-repar'),
                    // With a search, only the devices shown.
                    onPressed: shown.isEmpty
                        ? null
                        : () => ctl.allRepar([for (final t in shown) t.id]),
                    child: Text(l.allOk),
                  ),
                ],
              ),
              if (devices.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8),
                  child: Text(
                    l.untouchedN(untouched),
                    key: const Key('untouched-count'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
        if (query.isNotEmpty && shown.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: 24),
              child: Column(
                key: const Key('device-search-empty'),
                children: [
                  Icon(Icons.search, color: c.muted),
                  const SizedBox(height: 6),
                  Text(l.none, style: TextStyle(color: c.muted, fontSize: 13.5)),
                ],
              ),
            ),
          ),
        SliverList.builder(
          itemCount: groupList.length,
          itemBuilder: (_, i) => _Group(
            key: ValueKey('group-${groupList[i].key}'),
            ref: groupList[i].key,
            list: groupList[i].value,
            state: state,
            ctl: ctl,
            searching: query.isNotEmpty,
          ),
        ),
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 6),
              _UnmatchedSection(state: state, ctl: ctl),
            ],
          ),
        ),
      ],
    );
  }
}

/// One product reference. With several copies, the copies' cards are hidden
/// while they all share the same verdict and shown otherwise; the toggle at the
/// bottom overrides that until the verdicts change again.
class _Group extends StatefulWidget {
  const _Group({
    super.key,
    required this.ref,
    required this.list,
    required this.state,
    required this.ctl,
    this.searching = false,
  });
  final String ref;
  final List<Ticket> list;
  final ReturnState state;
  final ReturnController ctl;

  /// A search is active: the matching copies are always shown.
  final bool searching;

  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> {
  /// The user's choice from the toggle; null = automatic.
  bool? _open;

  Verdict? _uniform() {
    final verdicts = {for (final t in widget.list) widget.state.choiceOf(t.id).verdict};
    return verdicts.length == 1 ? verdicts.first : null;
  }

  Verdict? _lastUniform;

  @override
  void initState() {
    super.initState();
    _lastUniform = _uniform();
  }

  @override
  void didUpdateWidget(covariant _Group old) {
    super.didUpdateWidget(old);
    final u = _uniform();
    if (u != _lastUniform) {
      _lastUniform = u;
      _open = null;
    }
  }

  Future<void> _applyToGroup(List<String> ids, Verdict v, Verdict? uniform) async {
    final ctl = widget.ctl;
    ctl.applyToGroup(ids, v);
    if (v != Verdict.noRepar || uniform == Verdict.noRepar) return;
    final bon = await _askResend(context, widget.state.bons);
    if (bon != null && mounted) ctl.setResendBon(ids, bon);
  }

  @override
  Widget build(BuildContext context) {
    final ref = widget.ref;
    final list = widget.list;
    final state = widget.state;
    final ctl = widget.ctl;
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final ids = [for (final t in list) t.id];
    final uniform = _uniform();
    final ivs = {for (final t in list) state.choiceOf(t.id).intervention};
    final many = list.length > 1;
    final open = !many || (_open ?? (widget.searching || uniform == null));
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 9, 10, 2),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(child: RefText(ref)),
              const SizedBox(width: 8),
              Text(
                '×${list.length}',
                style: TextStyle(color: c.muted, fontSize: 12.5),
              ),
            ],
          ),
          if (list.length > 1) ...[
            const SizedBox(height: 7),
            VerdictButtons(
              keyPrefix: 'gv-$ref',
              selected: uniform,
              onSelected: (v) => _applyToGroup(ids, v, uniform),
            ),
            const SizedBox(height: 7),
            _InterventionDropdown(
              key: Key('giv-$ref'),
              value: ivs.length == 1 ? ivs.first : null,
              onChanged: (v) => ctl.setGroupIntervention(ids, v),
            ),
            if (uniform == Verdict.noRepar) ...[
              const SizedBox(height: 7),
              _ResendRow(key: Key('grs-$ref'), ids: ids, state: state, ctl: ctl),
            ],
          ],
          if (open)
            for (final t in list) _DeviceCard(ticket: t, state: state, ctl: ctl),
          if (many)
            Align(
              alignment: AlignmentDirectional.center,
              child: TextButton.icon(
                key: Key('copies-$ref'),
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => setState(() => _open = !open),
                icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                label: Text(open ? l.hideCopies : l.showCopies(list.length)),
              ),
            ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.ticket,
    required this.state,
    required this.ctl,
  });
  final Ticket ticket;
  final ReturnState state;
  final ReturnController ctl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final u = state.choiceOf(ticket.id);
    return Container(
      key: Key('device-${ticket.id}'),
      margin: const EdgeInsetsDirectional.only(top: 7, bottom: 7),
      padding: const EdgeInsetsDirectional.all(11),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: u.verdict != null ? c.muted : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(child: RefText(ticket.number)),
              if (ticket.missing) ...[
                const SizedBox(width: 8),
                const StatusPill(DisplayStatus.missing),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: RefText(
                    'N° ${ticket.currentBon ?? ''}',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          if (ticket.customer.name.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 2),
              child: Text(
                ticket.customer.name,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 7),
          VerdictButtons(
            keyPrefix: 'v-${ticket.id}',
            selected: u.verdict,
            onSelected: (v) async {
              ctl.setVerdict(ticket.id, v);
              if (v != Verdict.noRepar || u.verdict == Verdict.noRepar) return;
              final bon = await _askResend(context, state.bons);
              if (bon != null && context.mounted) ctl.setResendBon([ticket.id], bon);
            },
          ),
          if (u.verdict == Verdict.noRepar) ...[
            const SizedBox(height: 7),
            _ResendRow(key: Key('rs-${ticket.id}'), ids: [ticket.id], state: state, ctl: ctl),
          ],
          if (u.verdict != null && u.verdict != Verdict.noLivre) ...[
            const SizedBox(height: 7),
            _InterventionDropdown(
              key: Key('iv-${ticket.id}'),
              value: u.intervention,
              onChanged: (v) => ctl.setIntervention(ticket.id, v),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks whether a NO REPAR device goes back to SOFICLEF now, and on which new
/// bon. Returns the bon number, or null for "later".
Future<String?> _askResend(
  BuildContext context,
  Set<String> returnedBons, {
  String? initial,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ResendSheet(returnedBons: returnedBons, initial: initial),
);

class _ResendSheet extends StatefulWidget {
  const _ResendSheet({required this.returnedBons, this.initial});
  final Set<String> returnedBons;
  final String? initial;

  @override
  State<_ResendSheet> createState() => _ResendSheetState();
}

class _ResendSheetState extends State<_ResendSheet> {
  late final _bon = TextEditingController(text: widget.initial ?? '');
  String? _error;

  @override
  void dispose() {
    _bon.dispose();
    super.dispose();
  }

  void _send() {
    final l = AppLocalizations.of(context);
    final bon = _bon.text.trim();
    if (!bonNumberPattern.hasMatch(bon)) {
      setState(() => _error = l.errBon);
    } else if (widget.returnedBons.contains(bon)) {
      setState(() => _error = l.errBonSame);
    } else {
      Navigator.of(context).pop(bon);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.rsTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(l.rsSub),
            const SizedBox(height: 16),
            TextField(
              key: const Key('resend-bon'),
              controller: _bon,
              autofocus: true,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontFamily: AppTheme.mono,
                fontFamilyFallback: AppTheme.monoFallback,
              ),
              inputFormatters: bonNumberFormatters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: '${l.rsNewBon} *',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const Key('resend-confirm'),
                onPressed: _send,
                icon: const Icon(Icons.replay),
                label: Text(l.aResend),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: TextButton(
                key: const Key('resend-later'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.rsLater),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Under a NO REPAR device (or group): its resend bon, or a button to add one.
class _ResendRow extends StatelessWidget {
  const _ResendRow({
    super.key,
    required this.ids,
    required this.state,
    required this.ctl,
  });
  final List<String> ids;
  final ReturnState state;
  final ReturnController ctl;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final bons = {for (final id in ids) state.choiceOf(id).resendBon};
    Future<void> edit(String? initial) async {
      final bon = await _askResend(context, state.bons, initial: initial);
      if (bon != null && context.mounted) ctl.setResendBon(ids, bon);
    }

    if (bons.length == 1 && bons.first == null) {
      return OutlinedButton.icon(
        key: const Key('resend-add'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        onPressed: () => edit(null),
        icon: const Icon(Icons.replay, size: 18),
        label: Text(l.aResend),
      );
    }
    final one = bons.length == 1 ? bons.first : null;
    final col = c.status(DisplayStatus.atSoficlef);
    return Material(
      color: col.bg,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        key: const Key('resend-edit'),
        borderRadius: BorderRadius.circular(11),
        onTap: () => edit(one),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 10),
            child: Row(
              children: [
                Icon(Icons.replay, size: 18, color: col.fg),
                const SizedBox(width: 6),
                Text(
                  l.rsTag,
                  style: TextStyle(color: col.fg, fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: one != null
                      ? RefText('N° $one', style: TextStyle(color: col.fg, fontSize: 12.5))
                      : Text(l.rsMixed, style: TextStyle(color: col.fg, fontSize: 12.5)),
                ),
                IconButton(
                  key: const Key('resend-remove'),
                  tooltip: l.rsRemove,
                  icon: Icon(Icons.close, size: 18, color: col.fg),
                  onPressed: () => ctl.setResendBon(ids, null),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InterventionDropdown extends StatelessWidget {
  const _InterventionDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          hint: Text(AppLocalizations.of(context).iv),
          style: TextStyle(fontSize: 12.5, color: c.ink),
          items: [
            for (final i in interventions)
              DropdownMenuItem(value: i, child: Text(i)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _UnmatchedSection extends StatelessWidget {
  const _UnmatchedSection({required this.state, required this.ctl});
  final ReturnState state;
  final ReturnController ctl;

  Future<void> _add(BuildContext context) async {
    final line = await showModalBottomSheet<UnmatchedLine>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _UnmatchedSheet(),
    );
    if (line != null) ctl.addUnmatched(line);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.of(context).unmatchedTitle,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < state.unmatched.length; i++)
          Container(
            key: Key('unmatched-$i'),
            margin: const EdgeInsetsDirectional.only(bottom: 6),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: c.line),
            ),
            child: Row(
              children: [
                Flexible(child: RefText(state.unmatched[i].ref)),
                const SizedBox(width: 8),
                Text('×${state.unmatched[i].qty}'),
                if (state.unmatched[i].verdict != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    state.unmatched[i].verdict!.code,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
                if ((state.unmatched[i].note ?? '').isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.unmatched[i].note!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ] else
                  const Spacer(),
                IconButton(
                  key: Key('unmatched-del-$i'),
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => ctl.removeUnmatched(i),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          key: const Key('unmatched-add'),
          onPressed: () => _add(context),
          icon: const Icon(Icons.add, size: 18),
          label: Text(AppLocalizations.of(context).unmatchedAdd),
        ),
      ],
    );
  }
}

class _UnmatchedSheet extends StatefulWidget {
  const _UnmatchedSheet();
  @override
  State<_UnmatchedSheet> createState() => _UnmatchedSheetState();
}

class _UnmatchedSheetState extends State<_UnmatchedSheet> {
  final _ref = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _note = TextEditingController();
  Verdict? _verdict;

  @override
  void dispose() {
    _ref.dispose();
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    final ok = _ref.text.trim().isNotEmpty && qty >= 1;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: const Key('um-ref'),
                controller: _ref,
                decoration: InputDecoration(labelText: l.fRef),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: const Key('um-qty'),
                controller: _qty,
                keyboardType: TextInputType.number,
                inputFormatters: digitsFormatters,
                decoration: InputDecoration(labelText: l.fQty),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 10),
            VerdictButtons(
              keyPrefix: 'um-v',
              selected: _verdict,
              onSelected: (v) =>
                  setState(() => _verdict = _verdict == v ? null : v),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('um-note'),
              controller: _note,
              decoration: InputDecoration(labelText: l.fNote),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('um-save'),
                onPressed: ok
                    ? () => Navigator.of(context).pop(
                        UnmatchedLine(
                          ref: _ref.text.trim(),
                          qty: qty,
                          verdict: _verdict,
                          note: _note.text.trim().isEmpty
                              ? null
                              : _note.text.trim(),
                        ),
                      )
                    : null,
                child: Text(l.save),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- step 3

class _Step3 extends StatelessWidget {
  const _Step3({required this.state, required this.devices});
  final ReturnState state;
  final List<Ticket> devices;

  /// NO REPAR devices sent again on a new bon, by bon.
  Map<String, List<String>> _resends() {
    final m = <String, List<String>>{};
    for (final t in devices) {
      final u = state.choiceOf(t.id);
      if (u.verdict == Verdict.noRepar && u.resendBon != null) (m[u.resendBon!] ??= []).add(t.id);
    }
    return m;
  }

  String _status(AppLocalizations l, Verdict v) => switch (v) {
    Verdict.repar => l.stReady,
    Verdict.noRepar => l.stNotRepaired,
    Verdict.hg => l.stHg,
    Verdict.avoir => l.stAvoir,
    Verdict.echange => l.stExchange,
    Verdict.noLivre => l.stMissing,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final set = [
      for (final t in devices)
        if (state.choiceOf(t.id).verdict != null) t,
    ];
    final untouched = [
      for (final t in devices)
        if (state.choiceOf(t.id).verdict == null) t,
    ];
    final missing = set
        .where((t) => state.choiceOf(t.id).verdict == Verdict.noLivre)
        .length;
    final remain = untouched.length + missing;

    Widget list(List<Ticket> ts) => Padding(
      padding: const EdgeInsetsDirectional.only(top: 4),
      child: Wrap(
        spacing: 10,
        children: [
          for (final t in ts)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: RefText(
                    t.productRef,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: RefText(
                    t.number,
                    style: TextStyle(
                      fontSize: 12,
                      color: c.muted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    Widget card(
      StatusColor col,
      Widget title,
      int n,
      List<Ticket> ts,
      Key key,
    ) => Container(
      key: key,
      margin: const EdgeInsetsDirectional.only(bottom: 8),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 12,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: col.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: title),
              Text(
                '$n',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: col.fg,
                ),
              ),
            ],
          ),
          if (ts.isNotEmpty) list(ts),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final v in Verdict.values)
          if (set.any((t) => state.choiceOf(t.id).verdict == v))
            card(
              c.status(VerdictButtons.statusOf(v)),
              Row(
                children: [
                  Text(
                    v.code,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.status(VerdictButtons.statusOf(v)).fg,
                    ),
                  ),
                  Text(
                    ' · ${_status(l, v)}',
                    style: TextStyle(
                      color: c.status(VerdictButtons.statusOf(v)).fg,
                    ),
                  ),
                ],
              ),
              set.where((t) => state.choiceOf(t.id).verdict == v).length,
              set.where((t) => state.choiceOf(t.id).verdict == v).toList(),
              Key('sum-${v.wire}'),
            ),
        for (final MapEntry(key: bon, value: ids) in _resends().entries)
          card(
            c.status(DisplayStatus.atSoficlef),
            Row(
              children: [
                Icon(Icons.replay, size: 18, color: c.status(DisplayStatus.atSoficlef).fg),
                const SizedBox(width: 6),
                Text(
                  l.rsTag,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: c.status(DisplayStatus.atSoficlef).fg,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: RefText(
                    'N° $bon',
                    style: TextStyle(color: c.status(DisplayStatus.atSoficlef).fg),
                  ),
                ),
              ],
            ),
            ids.length,
            [for (final t in devices) if (ids.contains(t.id)) t],
            Key('sum-resend-$bon'),
          ),
        card(
          c.status(DisplayStatus.atSoficlef),
          Text(
            l.sumRest,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: c.status(DisplayStatus.atSoficlef).fg,
            ),
          ),
          remain,
          [
            ...untouched,
            ...set.where(
              (t) => state.choiceOf(t.id).verdict == Verdict.noLivre,
            ),
          ],
          const Key('sum-rest'),
        ),
        if (state.unmatched.isNotEmpty)
          Container(
            key: const Key('sum-unmatched'),
            padding: const EdgeInsetsDirectional.all(12),
            decoration: BoxDecoration(
              color: c.status(DisplayStatus.hg).bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: c.status(DisplayStatus.hg).fg,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.unmatchedWarn(state.unmatched.length),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.status(DisplayStatus.hg).fg,
                        ),
                      ),
                    ),
                  ],
                ),
                for (final u in state.unmatched)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 4),
                    child: Row(
                      children: [
                        Flexible(
                          child: RefText(
                            u.ref,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Text(' ×${u.qty}'),
                        if (u.verdict != null)
                          Text(
                            ' · ${u.verdict!.code}',
                            textDirection: TextDirection.ltr,
                          ),
                        if ((u.note ?? '').isNotEmpty)
                          Expanded(child: Text(' · ${u.note}')),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
