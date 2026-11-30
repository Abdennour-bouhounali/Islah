import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/bottom_action.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/wizard_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDate;
import 'pickup_controller.dart';
import 'widgets/agent_picker.dart';
import 'widgets/bon_card.dart';
import 'widgets/date_picker.dart';
import 'widgets/input_formatters.dart';
import 'widgets/photo_capture.dart';
import 'widgets/wizard_footer.dart';
import '../../core/widgets/search_field.dart';
import '../tickets/widgets/ticket_details_sheet.dart';

/// "Send to SOFICLEF": devices -> bon -> review. Ported from `V.pickup`.
class PickupWizard extends ConsumerStatefulWidget {
  const PickupWizard({super.key});

  @override
  ConsumerState<PickupWizard> createState() => _PickupWizardState();
}

class _PickupWizardState extends ConsumerState<PickupWizard> {
  @override
  void initState() {
    super.initState();
    // Feeds the waiting devices to the controller, including the value already
    // there. The listener is closed with the widget, so it never reaches a
    // disposed notifier.
    ref.listenManual(ticketsInStatusesProvider(pickupStatusesKey), (_, next) {
      final v = next.value;
      if (v != null) ref.read(pickupControllerProvider.notifier).syncTickets(v);
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final ctl = ref.read(pickupControllerProvider.notifier);
    final s = ref.watch(pickupControllerProvider);
    final waiting = ref.watch(ticketsInStatusesProvider(pickupStatusesKey));

    // Never leave while the save is in flight: the user must see its outcome.
    final canLeaveFreely = !s.submitting && (s.done || (s.step == 1 && !s.hasEnteredData));

    return PopScope(
      canPop: canLeaveFreely,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || s.submitting) return;
        if (s.step > 1) {
          ctl.prev();
          return;
        }
        final leave = await _confirmLeave(context);
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: WizardScaffold(
        title: t.tPick,
        step: s.step,
        stepLabels: [t.st1, t.st2, t.st3],
        // Step 1 is a long device list: given as slivers so rows build lazily.
        body: s.step == 1
            ? null
            : switch (s.step) {
                2 => const _BonStep(),
                _ => const _ReviewStep(),
              },
        slivers: s.step == 1 ? [_DevicesStep(waiting: waiting)] : null,
        bottom: _Footer(),
      ),
    );
  }
}

Future<bool> _confirmLeave(BuildContext context) async {
  final t = AppLocalizations.of(context);
  final r = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.leaveSend, style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(t.leaveLost),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('leave-confirm'),
                style: FilledButton.styleFrom(backgroundColor: Theme.of(sheet).colorScheme.error),
                onPressed: () => Navigator.of(sheet).pop(true),
                child: Text(t.leaveQuit),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: TextButton(
                key: const Key('leave-stay'),
                onPressed: () => Navigator.of(sheet).pop(false),
                child: Text(t.leaveStay),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return r ?? false;
}

// ------------------------------------------------------------------ footer

class _Footer extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final s = ref.watch(pickupControllerProvider);
    final ctl = ref.read(pickupControllerProvider.notifier);

    Widget back() => OutlinedButton(
          key: const Key('pickup-prev'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(88, 48)),
          onPressed: s.submitting ? null : ctl.prev,
          child: Text(t.prev),
        );

    if (s.step == 1) {
      return Row(
        children: [
          Flexible(
            flex: 2,
            child: Text(
              t.pkSel(s.selected.length, s.tickets.length),
              key: const Key('pickup-counter'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.muted, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: BottomAction(
              key: const Key('pickup-next'),
              label: t.next,
              onPressed: s.selected.isEmpty ? null : ctl.next,
            ),
          ),
        ],
      );
    }
    if (s.step == 2) {
      return WizardFooter(
        back: back(),
        main: BottomAction(key: const Key('pickup-next'), label: t.next, onPressed: ctl.next),
      );
    }
    return WizardFooter(
      back: back(),
      main: BottomAction(
        key: const Key('pickup-confirm'),
        label: t.confirmShip,
        icon: Icons.check,
        busy: s.submitting,
        onPressed: s.selected.isEmpty ? null : () => _submit(context, ref),
      ),
    );
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.maybeOf(context);
    final staleMsg = t.errStaleList;
    final outcome = await ref.read(pickupControllerProvider.notifier).submit();
    final bon = ref.read(pickupControllerProvider).created;
    switch (outcome) {
      case PickupOutcome.success:
        messenger.showSnackBar(SnackBar(content: Text(t.shipOk(bon ?? ''))));
        router?.pushReplacement(Routes.shipment(bon!));
      case PickupOutcome.duplicate:
        break; // the controller moved to step 2; the field shows the error
      case PickupOutcome.stale:
        messenger.showSnackBar(SnackBar(content: Text(staleMsg)));
      case PickupOutcome.network:
        messenger.showSnackBar(SnackBar(content: Text(t.errNetwork)));
      case PickupOutcome.generic:
        messenger.showSnackBar(SnackBar(content: Text(t.errGeneric)));
    }
  }
}

// ------------------------------------------------------------------ step 1

/// Step 1 as a sliver: the device rows are built lazily while scrolling
/// ([WizardScaffold.slivers]).
class _DevicesStep extends ConsumerStatefulWidget {
  const _DevicesStep({required this.waiting});
  final AsyncValue<List<Ticket>> waiting;

  @override
  ConsumerState<_DevicesStep> createState() => _DevicesStepState();
}

class _DevicesStepState extends ConsumerState<_DevicesStep> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final waiting = widget.waiting;
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final s = ref.watch(pickupControllerProvider);
    final ctl = ref.read(pickupControllerProvider.notifier);

    if (waiting.hasError && s.tickets.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(t.errGeneric))),
      );
    }
    if (!waiting.hasValue && s.tickets.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
      );
    }
    if (s.tickets.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          key: const Key('pickup-empty'),
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Text(
              t.pkEmpty,
              style: TextStyle(color: c.muted),
            ),
          ),
        ),
      );
    }

    // The search only narrows what is shown; the selection is kept.
    final groups = <String, List<Ticket>>{};
    for (final tk in s.tickets) {
      if (!matchesQuery(_q, [tk.productRef, tk.number, tk.customer.name, tk.customer.phone, tk.fault])) continue;
      groups.putIfAbsent(tk.productRef, () => []).add(tk);
    }
    final allOn = s.selected.length == s.tickets.length;

    // One flat list of rows (group header, then its devices) for the lazy list.
    final rows = <Widget Function()>[
      for (final e in groups.entries) ...[
        () => _GroupRow(ref: e.key, tickets: e.value),
        for (final tk in e.value) () => _DeviceRow(ticket: tk),
      ],
    ];

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 8),
            child: Text(t.pkHelp, style: TextStyle(color: c.muted, fontSize: 13)),
          ),
        ),
        SliverToBoxAdapter(
            child: SearchField(
              key: const Key('pickup-search'),
              hint: t.search,
              padding: const EdgeInsetsDirectional.only(bottom: 4),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
        SliverToBoxAdapter(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: const Key('pickup-all'),
              onPressed: ctl.toggleAll,
              child: Text(allOn ? t.selNone : t.selAll),
            ),
          ),
        ),
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (_, i) => rows[i](),
        ),
      ],
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.value, required this.onTap, required this.child, this.sub = false, this.trailing, super.key});
  final bool? value; // null = partial
  final VoidCallback onTap;
  final Widget child;
  final bool sub;

  /// After the content, outside the tap-to-select area (e.g. "see details").
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = value != false;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: 8, start: sub ? 16 : 0),
      child: Material(
        color: sub ? c.surface : c.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sub ? 12 : 14),
          side: BorderSide(color: on ? c.primary : Colors.transparent, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(sub ? 12 : 14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  IgnorePointer(child: Checkbox(tristate: true, value: value, onChanged: (_) {})),
                  const SizedBox(width: 4),
                  Expanded(child: child),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupRow extends ConsumerWidget {
  const _GroupRow({required this.ref, required this.tickets});
  final String ref;
  final List<Ticket> tickets;

  @override
  Widget build(BuildContext context, WidgetRef wref) {
    final c = context.colors;
    final sel = wref.watch(pickupControllerProvider.select((s) => s.selected));
    final n = tickets.where((t) => sel.contains(t.id)).length;
    return _Check(
      key: Key('grp-$ref'),
      value: n == 0 ? false : (n == tickets.length ? true : null),
      onTap: () => wref.read(pickupControllerProvider.notifier).toggleGroup(tickets.map((t) => t.id)),
      child: Row(
        children: [
          Expanded(child: RefText(ref, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text('$n/${tickets.length}', style: TextStyle(color: c.muted, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _DeviceRow extends ConsumerWidget {
  const _DeviceRow({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final on = ref.watch(pickupControllerProvider.select((s) => s.selected.contains(ticket.id)));
    return _Check(
      key: Key('dev-${ticket.id}'),
      sub: true,
      value: on,
      onTap: () => ref.read(pickupControllerProvider.notifier).toggle(ticket.id),
      // Tapping the row selects it; this button shows the device (fault, photos).
      trailing: IconButton(
        key: Key('dev-info-${ticket.id}'),
        tooltip: t.seeDetails,
        icon: Icon(ticket.photoIds.isEmpty ? Icons.info_outline : Icons.photo_library_outlined, color: c.primary),
        onPressed: () => showTicketDetails(context, ticket),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          RefText(ticket.number, style: const TextStyle(fontSize: 13)),
          Text(ticket.customer.name, style: TextStyle(color: c.muted, fontSize: 12.5)),
          if (ticket.fault != null && ticket.fault!.trim().isNotEmpty)
            Text(
              ticket.fault!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.ink, fontSize: 12.5),
            ),
          if (ticket.status == TicketStatus.toResend)
            // The pill does not wrap: on a narrow screen it shrinks instead of overflowing.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: StatusPill(DisplayStatus.toResend, suffix: ' · ${t.cycleN('${ticket.cycleCount + 1}')}'),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ step 2

class _BonStep extends ConsumerStatefulWidget {
  const _BonStep();
  @override
  ConsumerState<_BonStep> createState() => _BonStepState();
}

class _BonStepState extends ConsumerState<_BonStep> {
  late final TextEditingController _bon;
  bool _photoBusy = false;

  @override
  void initState() {
    super.initState();
    _bon = TextEditingController(text: ref.read(pickupControllerProvider).bon);
  }

  @override
  void dispose() {
    _bon.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final s = ref.read(pickupControllerProvider);
    final today = dateOnly(DateTime.now());
    final d = await showLatinDigitsDatePicker(
      context: context,
      initialDate: s.date.isAfter(today) ? today : s.date,
      firstDate: DateTime(today.year - 2),
      lastDate: today,
    );
    if (d != null) ref.read(pickupControllerProvider.notifier).setDate(d);
  }

  Future<void> _pickPhoto() async {
    if (_photoBusy) return;
    final bytes = await captureBonPhoto(
      context: context,
      store: ref.read(photoStoreProvider),
      setBusy: (b) {
        if (mounted) setState(() => _photoBusy = b);
      },
    );
    if (bytes != null && mounted) ref.read(pickupControllerProvider.notifier).setPhoto(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final s = ref.watch(pickupControllerProvider);
    final ctl = ref.read(pickupControllerProvider.notifier);
    final errColor = Theme.of(context).colorScheme.error;

    final bonError = switch (s.error) {
      PickupError.bon => t.errBon,
      PickupError.duplicate => t.errDup,
      _ => null,
    };
    final dateError = s.error == PickupError.futureDate
        ? t.errFuture
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('pickup-bon'),
          controller: _bon,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          inputFormatters: bonNumberFormatters,
          style: const TextStyle(fontFamily: AppTheme.mono, fontFamilyFallback: AppTheme.monoFallback),
          decoration: InputDecoration(labelText: '${t.fBon} *', hintText: '35417', errorText: bonError),
          onChanged: ctl.setBon,
        ),
        const SizedBox(height: 14),
        InkWell(
          key: const Key('pickup-date'),
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: t.fDate,
              errorText: dateError,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(fmtDate(s.date)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SoficlefAgentPicker(value: s.agent, onChanged: ctl.setAgent, hasError: s.error == PickupError.agent),
        if (s.error == PickupError.agent)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 6),
            child: Text(t.errAgent, style: TextStyle(color: errColor, fontSize: 12.5)),
          ),
        const SizedBox(height: 14),
        if (s.photo == null)
          OutlinedButton.icon(
            key: const Key('pickup-scan'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _photoBusy ? null : _pickPhoto,
            icon: _photoBusy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                : const Icon(Icons.photo_camera_outlined, size: 18),
            label: Text(t.scan),
          )
        else
          Container(
            padding: const EdgeInsetsDirectional.all(8),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(s.photo!, key: const Key('pickup-photo'), width: 72, height: 72, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(t.scanOk)),
                IconButton(
                  key: const Key('pickup-photo-remove'),
                  tooltip: t.photoRemove,
                  onPressed: () => ctl.setPhoto(null),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ step 3

class _ReviewStep extends ConsumerWidget {
  const _ReviewStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final s = ref.watch(pickupControllerProvider);
    final stale = s.error == PickupError.stale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8),
          child: Text(t.pkCmp, style: TextStyle(color: c.muted, fontSize: 13)),
        ),
        if (stale)
          Container(
            key: const Key('pickup-stale'),
            margin: const EdgeInsetsDirectional.only(bottom: 10),
            padding: const EdgeInsetsDirectional.all(10),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(t.errStaleList),
          ),
        if (s.agent != null)
          BonCard(bonNumber: s.bon.trim(), date: s.date, agent: s.agent!, lines: s.lines),
        if (s.photo != null)
          Row(
            children: [
              const Icon(Icons.check, size: 16),
              const SizedBox(width: 6),
              Text(t.scanOk, style: TextStyle(color: c.muted, fontSize: 13)),
            ],
          ),
      ],
    );
  }
}
