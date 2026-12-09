/// The admin's corrections (lib/core/data/admin_edit.dart): one bottom sheet
/// per correction. Each `show...` asks, writes, says how it went in a snackbar
/// and returns true when something was corrected.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/admin_edit.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/models/soficlef_docs.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/photo_strip.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDate, ltr;

/// What to tell the admin when a correction is refused.
String adminEditError(AppLocalizations l, Object e) {
  if (e is WorkflowError) {
    if (e.code == WorkflowErrorCode.stale) return l.errStale;
    if (e.code == WorkflowErrorCode.duplicateBon) return l.errDupBon(ltr(e.detail ?? ''));
    return switch (e.detail) {
      EditRefusal.noBon => l.aeErrNoBon,
      EditRefusal.returned => l.aeErrReturned,
      EditRefusal.lastUnit => l.aeErrLastUnit,
      EditRefusal.superseded => l.aeErrSuperseded,
      EditRefusal.movedOn => l.aeErrMovedOn,
      'same' => l.errNoChange,
      _ => l.errGeneric,
    };
  }
  if (e is FirebaseException && e.code == 'unavailable') return l.errNetwork;
  return l.errGeneric;
}

/// Runs [edit] with the admin edit service and shows the outcome. True when it was written.
Future<bool> runAdminEdit(BuildContext context, Future<void> Function(AdminEdit service, Actor by) edit) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  String text;
  var ok = false;
  try {
    await edit(container.read(adminEditProvider), container.read(actorProvider));
    ok = true;
    text = l.aeDone;
    try {
      container.invalidate(statusCountsProvider);
    } catch (_) {}
  } catch (e, st) {
    debugPrint('$e\n$st');
    text = adminEditError(l, e);
  }
  messenger.showSnackBar(SnackBar(content: Text(text)));
  return ok;
}

Future<T?> _sheet<T>(BuildContext context, Widget Function(BuildContext sheet) builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(sheet).bottom),
          child: SingleChildScrollView(child: builder(sheet)),
        ),
      ),
    );

/// Title, the fields, then the main action and "cancel" at the bottom.
class _Form extends StatelessWidget {
  const _Form({required this.title, required this.children, required this.action, required this.onAction, this.subtitle});
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          RefText(subtitle!, style: TextStyle(color: context.colors.muted, fontWeight: FontWeight.w500)),
        ],
        const SizedBox(height: 14),
        ...children,
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton(key: const Key('ae-confirm'), onPressed: onAction, child: Text(action)),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: TextButton(
            key: const Key('ae-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).cancel),
          ),
        ),
      ],
    );
  }
}

/// A date shown as dd/MM/yyyy; a tap opens the calendar.
class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onChanged});
  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
        key: const Key('ae-date'),
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2020),
            lastDate: DateTime(now.year + 1, 12, 31),
          );
          // The time of day is kept: only the day is corrected.
          if (picked != null) {
            onChanged(DateTime(picked.year, picked.month, picked.day, value.hour, value.minute, value.second));
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.event_outlined)),
          child: RefText(fmtDate(value)),
        ),
      );
}

// ------------------------------------------------------------------ device

/// Reference, fault and new photos of one device.
Future<bool> showDeviceInfoSheet(BuildContext context, Ticket ticket) async {
  final input = await _sheet<({String ref, String fault, List<Uint8List> photos})>(
    context,
    (_) => _DeviceInfoForm(ticket: ticket),
  );
  if (input == null || !context.mounted) return false;
  return runAdminEdit(
    context,
    (service, by) => service.deviceInfo(
      by: by,
      ticketId: ticket.id,
      productRef: input.ref,
      fault: input.fault,
      newPhotos: input.photos,
    ),
  );
}

class _DeviceInfoForm extends ConsumerStatefulWidget {
  const _DeviceInfoForm({required this.ticket});
  final Ticket ticket;

  @override
  ConsumerState<_DeviceInfoForm> createState() => _DeviceInfoFormState();
}

class _DeviceInfoFormState extends ConsumerState<_DeviceInfoForm> {
  late final _ref = TextEditingController(text: widget.ticket.productRef);
  late final _fault = TextEditingController(text: widget.ticket.fault ?? '');
  final _photos = <Uint8List>[];
  bool _busy = false;
  bool _refMissing = false;

  @override
  void dispose() {
    _ref.dispose();
    _fault.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final picked = await pickPhotos(
      context: context,
      store: ref.read(photoStoreProvider),
      setBusy: (b) => setState(() => _busy = b),
      limit: maxNewPhotosPerEdit - _photos.length,
    );
    if (mounted && picked.isNotEmpty) setState(() => _photos.addAll(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _Form(
      title: l.aeDevice,
      subtitle: widget.ticket.number,
      action: l.save,
      onAction: _busy
          ? null
          : () {
              if (_ref.text.trim().isEmpty) {
                setState(() => _refMissing = true);
                return;
              }
              Navigator.of(context).pop((ref: _ref.text, fault: _fault.text, photos: List.of(_photos)));
            },
      children: [
        TextField(
          key: const Key('ae-ref'),
          controller: _ref,
          textDirection: TextDirection.ltr,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: l.fRef, errorText: _refMissing ? l.aeRefReq : null),
          onChanged: (_) {
            if (_refMissing) setState(() => _refMissing = false);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('ae-fault'),
          controller: _fault,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(labelText: l.fFault),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var i = 0; i < _photos.length; i++)
              InputChip(
                key: Key('ae-photo-$i'),
                avatar: ClipOval(child: Image.memory(_photos[i], width: 24, height: 24, fit: BoxFit.cover)),
                label: Text('${i + 1}'),
                onDeleted: () => setState(() => _photos.removeAt(i)),
              ),
            if (_photos.length < maxNewPhotosPerEdit)
              OutlinedButton.icon(
                key: const Key('ae-add-photo'),
                onPressed: _busy ? null : _addPhoto,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(l.aeAddPhoto),
              ),
          ],
        ),
      ],
    );
  }
}

/// Any status for one device, with the reason.
Future<bool> showDeviceStatusSheet(BuildContext context, Ticket ticket) async {
  final input = await _sheet<({DisplayStatus status, String reason})>(context, (_) => _StatusForm(ticket: ticket));
  if (input == null || !context.mounted) return false;
  final missing = input.status == DisplayStatus.missing;
  return runAdminEdit(
    context,
    (service, by) => service.deviceStatus(
      by: by,
      ticketId: ticket.id,
      status: missing ? TicketStatus.atSoficlef : TicketStatus.values.byName(input.status.name),
      missing: missing,
      reason: input.reason,
    ),
  );
}

class _StatusForm extends StatefulWidget {
  const _StatusForm({required this.ticket});
  final Ticket ticket;

  @override
  State<_StatusForm> createState() => _StatusFormState();
}

class _StatusFormState extends State<_StatusForm> {
  final _reason = TextEditingController();
  DisplayStatus? _to;
  bool _reasonMissing = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    return _Form(
      title: l.aeStatus,
      subtitle: widget.ticket.number,
      action: l.confirm,
      onAction: _to == null
          ? null
          : () {
              if (_reason.text.trim().isEmpty) {
                setState(() => _reasonMissing = true);
                return;
              }
              Navigator.of(context).pop((status: _to!, reason: _reason.text));
            },
      children: [
        Container(
          padding: const EdgeInsetsDirectional.all(10),
          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
          child: Text(l.aeStatusWarn, style: TextStyle(fontSize: 13, height: 1.5, color: c.muted)),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in DisplayStatus.values)
              if (s != widget.ticket.display)
                InkWell(
                  key: Key('ae-status-${s.name}'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _to = s),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _to == s ? c.primary : Colors.transparent, width: 2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _to == s ? Icons.radio_button_checked : Icons.radio_button_off,
                          size: 18,
                          color: _to == s ? c.primary : c.muted,
                        ),
                        const SizedBox(width: 6),
                        StatusPill(s),
                      ],
                    ),
                  ),
                ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('ae-reason'),
          controller: _reason,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(labelText: l.fReason, errorText: _reasonMissing ? l.aeReasonReq : null),
          onChanged: (_) {
            if (_reasonMissing) setState(() => _reasonMissing = false);
          },
        ),
      ],
    );
  }
}

/// The verdict of one trip (the cycle answered by a return document).
Future<bool> showVerdictSheet(BuildContext context, Ticket ticket, Cycle cycle) async {
  final returnId = cycle.returnId;
  if (returnId == null) return false;
  final input = await _sheet<({Verdict verdict, String? intervention})>(
    context,
    (_) => _VerdictForm(ticket: ticket, cycle: cycle),
  );
  if (input == null || !context.mounted) return false;
  return runAdminEdit(
    context,
    (service, by) => service.returnVerdict(
      by: by,
      returnId: returnId,
      ticketId: ticket.id,
      verdict: input.verdict,
      intervention: input.intervention,
    ),
  );
}

class _VerdictForm extends StatefulWidget {
  const _VerdictForm({required this.ticket, required this.cycle});
  final Ticket ticket;
  final Cycle cycle;

  @override
  State<_VerdictForm> createState() => _VerdictFormState();
}

class _VerdictFormState extends State<_VerdictForm> {
  late Verdict? _verdict = widget.cycle.verdict;
  late String? _intervention = interventions.contains(widget.cycle.intervention) ? widget.cycle.intervention : null;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final back = _verdict != null && _verdict != Verdict.noLivre;
    return _Form(
      title: l.aeVerdict,
      subtitle: '${widget.ticket.number} · ${widget.cycle.returnDocNumber ?? ''}',
      action: l.save,
      onAction: _verdict == null
          ? null
          : () => Navigator.of(context).pop((verdict: _verdict!, intervention: back ? _intervention : null)),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in Verdict.values)
              InkWell(
                key: Key('ae-verdict-${v.wire}'),
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _verdict = v),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _verdict == v ? c.primary : Colors.transparent, width: 2),
                  ),
                  child: VerdictPill(v),
                ),
              ),
          ],
        ),
        if (back) ...[
          const SizedBox(height: 12),
          InputDecorator(
            decoration: InputDecoration(labelText: l.iv),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                key: const Key('ae-intervention'),
                isExpanded: true,
                isDense: true,
                value: _intervention,
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('—')),
                  for (final i in interventions) DropdownMenuItem<String?>(value: i, child: RefText(i)),
                ],
                onChanged: (v) => setState(() => _intervention = v),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(l.aeVerdictNote, style: TextStyle(fontSize: 13, height: 1.5, color: c.muted)),
      ],
    );
  }
}

// --------------------------------------------------------------------- bon

/// Number, date and agent of a bon. Returns the bon's number after the
/// correction (it may be new), or null when nothing was written.
Future<String?> showBonHeaderSheet(BuildContext context, Shipment shipment) async {
  final input = await _sheet<({String number, DateTime date, SoficlefAgent agent})>(
    context,
    (_) => _BonHeaderForm(shipment: shipment),
  );
  if (input == null || !context.mounted) return null;
  final ok = await runAdminEdit(
    context,
    (service, by) => service.bonHeader(
      by: by,
      bonNumber: shipment.bonNumber,
      newNumber: input.number,
      date: input.date,
      agent: input.agent,
    ),
  );
  return ok ? input.number.trim() : null;
}

class _BonHeaderForm extends ConsumerStatefulWidget {
  const _BonHeaderForm({required this.shipment});
  final Shipment shipment;

  @override
  ConsumerState<_BonHeaderForm> createState() => _BonHeaderFormState();
}

class _BonHeaderFormState extends ConsumerState<_BonHeaderForm> {
  late final _number = TextEditingController(text: widget.shipment.bonNumber);
  late DateTime _date = widget.shipment.date;
  late SoficlefAgent _agent = widget.shipment.agent;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final known = ref.watch(allAgentsProvider).value ?? const <SoficlefAgent>[];
    // The bon's own agent stays offered even when it left the directory.
    final agents = [
      if (!known.any((a) => a.id == widget.shipment.agent.id)) widget.shipment.agent,
      ...known,
    ];
    return _Form(
      title: l.aeBon,
      subtitle: widget.shipment.bonNumber,
      action: l.save,
      onAction: _number.text.trim().isEmpty
          ? null
          : () => Navigator.of(context).pop((number: _number.text, date: _date, agent: _agent)),
      children: [
        TextField(
          key: const Key('ae-bon-number'),
          controller: _number,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l.fBon),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        _DateField(label: l.fDate, value: _date, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 12),
        InputDecorator(
          decoration: InputDecoration(labelText: l.fAgent),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: const Key('ae-bon-agent'),
              isExpanded: true,
              isDense: true,
              value: _agent.id,
              items: [
                for (final a in agents) DropdownMenuItem<String>(value: a.id, child: Text(a.fullName)),
              ],
              onChanged: (id) => setState(() => _agent = agents.firstWhere((a) => a.id == id, orElse: () => _agent)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Devices waiting to be sent, to add to [shipment].
Future<bool> showBonAddSheet(BuildContext context, Shipment shipment) async {
  final ids = await _sheet<List<String>>(context, (_) => _BonAddForm(shipment: shipment));
  if (ids == null || ids.isEmpty || !context.mounted) return false;
  return runAdminEdit(
    context,
    (service, by) => service.bonAdd(by: by, bonNumber: shipment.bonNumber, ticketIds: ids),
  );
}

class _BonAddForm extends ConsumerStatefulWidget {
  const _BonAddForm({required this.shipment});
  final Shipment shipment;

  @override
  ConsumerState<_BonAddForm> createState() => _BonAddFormState();
}

class _BonAddFormState extends ConsumerState<_BonAddForm> {
  final _picked = <String>{};

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final waiting = ref.watch(
      ticketsInStatusesProvider(statusesKey(const [TicketStatus.received, TicketStatus.toResend])),
    );
    final list = waiting.value ?? const <Ticket>[];
    return _Form(
      title: l.aeBonAdd,
      subtitle: widget.shipment.bonNumber,
      action: l.aeBonAddN('${_picked.length}'),
      onAction: _picked.isEmpty ? null : () => Navigator.of(context).pop(_picked.toList()),
      children: [
        if (waiting.isLoading)
          const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
        else if (list.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
            child: Text(l.aeBonAddNone, key: const Key('ae-add-none'), style: TextStyle(color: c.muted)),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final t in list)
                  CheckboxListTile(
                    key: Key('ae-add-${t.id}'),
                    contentPadding: EdgeInsetsDirectional.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _picked.contains(t.id),
                    onChanged: (v) => setState(() => v == true ? _picked.add(t.id) : _picked.remove(t.id)),
                    title: Row(
                      children: [
                        Flexible(child: RefText(t.productRef)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: RefText(
                            t.number,
                            style: TextStyle(color: c.muted, fontSize: 12.5, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(t.customer.name, style: TextStyle(color: c.muted, fontSize: 12.5)),
                    secondary: StatusPill(t.display),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Asks, then takes [ticket] out of the bon.
Future<bool> confirmBonRemove(BuildContext context, String bonNumber, Ticket ticket) async {
  final ok = await _sheet<bool>(context, (sheet) {
    final l = AppLocalizations.of(sheet);
    return _Form(
      title: l.aeBonRemove,
      subtitle: bonNumber,
      action: l.confirm,
      onAction: () => Navigator.of(sheet).pop(true),
      children: [
        Text(l.aeBonRemoveAsk(ltr(ticket.number)), key: const Key('ae-remove-message'), style: const TextStyle(height: 1.5)),
      ],
    );
  });
  if (ok != true || !context.mounted) return false;
  return runAdminEdit(
    context,
    (service, by) => service.bonRemove(by: by, bonNumber: bonNumber, ticketIds: [ticket.id]),
  );
}

// ------------------------------------------------------------------ return

/// Number and date of a return document.
Future<bool> showReturnHeaderSheet(BuildContext context, ReturnDoc doc) async {
  final input = await _sheet<({String number, DateTime date})>(context, (_) => _ReturnHeaderForm(doc: doc));
  if (input == null || !context.mounted) return false;
  return runAdminEdit(
    context,
    (service, by) => service.returnHeader(by: by, returnId: doc.id, docNumber: input.number, date: input.date),
  );
}

class _ReturnHeaderForm extends StatefulWidget {
  const _ReturnHeaderForm({required this.doc});
  final ReturnDoc doc;

  @override
  State<_ReturnHeaderForm> createState() => _ReturnHeaderFormState();
}

class _ReturnHeaderFormState extends State<_ReturnHeaderForm> {
  late final _number = TextEditingController(text: widget.doc.docNumber);
  late DateTime _date = widget.doc.date;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _Form(
      title: l.aeReturn,
      subtitle: widget.doc.docNumber,
      action: l.save,
      onAction: _number.text.trim().isEmpty
          ? null
          : () => Navigator.of(context).pop((number: _number.text, date: _date)),
      children: [
        TextField(
          key: const Key('ae-return-number'),
          controller: _number,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l.fBon),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        _DateField(label: l.fDate, value: _date, onChanged: (d) => setState(() => _date = d)),
      ],
    );
  }
}

/// The pencil of an app bar or a row: a correction only the admin sees.
class AdminEditButton extends StatelessWidget {
  const AdminEditButton({super.key, required this.tooltip, required this.onPressed, this.icon = Icons.edit_outlined});
  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => IconButton(tooltip: tooltip, icon: Icon(icon), onPressed: onPressed);
}
