import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/communes.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/models/ticket_status.dart' show DisplayStatus;
import '../../core/widgets/bottom_action.dart';
import '../../core/widgets/phone_actions.dart'
    show LatinDigitsFormatter, latinDigits;
import '../../core/widgets/ref_text.dart';
import 'new_reception_controller.dart';
import 'widgets/customer_card.dart' show placeText;
import 'widgets/cycle_card.dart' show fmtDate;

String _communeLabel(Commune c, String lang) =>
    lang == 'ar' ? '${c.ar} — ${c.fr}' : '${c.fr} — ${c.ar}';

class NewReceptionPage extends ConsumerStatefulWidget {
  const NewReceptionPage({super.key});

  @override
  ConsumerState<NewReceptionPage> createState() => _NewReceptionPageState();
}

class _NewReceptionPageState extends ConsumerState<NewReceptionPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _recoverLostPhoto();
  }

  /// Android may kill the app while the camera is open: pick the photo back up.
  Future<void> _recoverLostPhoto() async {
    try {
      final lost = await ImagePicker().retrieveLostData();
      final file = lost.file;
      if (lost.isEmpty || file == null) return;
      final bytes = await ref.read(photoStoreProvider).compress(file.path);
      if (!mounted) return;
      final ctl = ref.read(newReceptionProvider.notifier);
      final lines = ref.read(newReceptionProvider).lines;
      ctl.setPhoto(
        lines.firstWhere((l) => l.photo == null, orElse: () => lines.first).id,
        bytes,
      );
    } catch (e, st) {
      debugPrint('$e\n$st');
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = v);
    });
  }

  Future<void> _save() async {
    final id = await ref.read(newReceptionProvider.notifier).submit();
    if (id != null && mounted) context.pushReplacement(Routes.receptionDone(id));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final s = ref.watch(newReceptionProvider);
    final ctl = ref.read(newReceptionProvider.notifier);
    final user = ref.watch(currentUserProvider);
    final distinctLines = s.lines.length;
    final errText = switch (s.error) {
      null => null,
      ReceptionFormError.network => t.errNetwork,
      ReceptionFormError.generic => t.errGeneric,
    };

    return PopScope(
      // No leaving while the reception is being written.
      canPop: !s.busy,
      child: Scaffold(
        appBar: AppBar(title: Text(t.tNew)),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 20),
                children: [
                  _Section(t.secClient),
                  if (s.customer != null)
                    _SelectedCustomer(
                      customer: s.customer!,
                      notice: s.existsNotice,
                    )
                  else if (s.newCustomer)
                    _NewCustomerForm(state: s)
                  else
                    _CustomerSearch(
                      controller: _search,
                      query: _query,
                      error: s.showErrors && !s.customerChosen,
                      onChanged: _onSearch,
                      onNew: () => ctl.startNewCustomer(_search.text),
                    ),
                  if (s.showErrors && !s.customerChosen)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 6),
                      child: Text(
                        t.errClient,
                        key: const Key('err-client'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  _Section(t.secProducts),
                  for (var i = 0; i < s.lines.length; i++)
                    _LineCard(
                      key: ValueKey('line-${s.lines[i].id}'),
                      index: i,
                      line: s.lines[i],
                      canRemove: s.lines.length > 1,
                      showErrors: s.showErrors,
                    ),
                  OutlinedButton.icon(
                    key: const Key('add-line'),
                    onPressed: ctl.addLine,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(t.addLine),
                  ),
                  const SizedBox(height: 14),
                  _InfoRow(Icons.schedule, t.auto(fmtDate(DateTime.now()))),
                  if (user != null)
                    _InfoRow(Icons.person_outline, t.recvBy2(user.displayName)),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.line)),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (s.showErrors && !s.valid && errText == null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 6),
                          child: Text(
                            t.errReq,
                            key: const Key('err-req'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      if (errText != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 6),
                          child: Text(
                            errText,
                            key: const Key('form-error'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        child: Text(
                          t.sumLines(t.nUnits(s.total), t.nRefs(distinctLines)),
                          key: const Key('total'),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: c.muted),
                        ),
                      ),
                      BottomAction(
                        key: const Key('save'),
                        label: t.saveRecv,
                        icon: Icons.check,
                        busy: s.busy,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 6, bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: context.colors.muted),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 16, color: context.colors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: context.colors.muted),
          ),
        ),
      ],
    ),
  );
}

BoxDecoration _card(BuildContext context, {Color? border}) {
  final c = context.colors;
  return BoxDecoration(
    color: c.surface,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(
      color: border ?? c.line,
      width: border == null ? 1 : 1.5,
    ),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.name);
  final String name;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final ini = parts.isEmpty
        ? '?'
        : parts.take(2).map((p) => p.characters.first).join().toUpperCase();
    return CircleAvatar(
      radius: 18,
      backgroundColor: c.accentSoft,
      child: Text(
        ini,
        style: TextStyle(
          color: c.accent,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- customer

class _CustomerSearch extends ConsumerStatefulWidget {
  const _CustomerSearch({
    required this.controller,
    required this.query,
    required this.error,
    required this.onChanged,
    required this.onNew,
  });

  final TextEditingController controller;
  final String query;
  final bool error;
  final ValueChanged<String> onChanged;
  final VoidCallback onNew;

  @override
  ConsumerState<_CustomerSearch> createState() => _CustomerSearchState();
}

class _CustomerSearchState extends ConsumerState<_CustomerSearch> {
  // Results of the previous query, shown while the next ones load (no flicker while typing).
  List<Customer>? _last;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final controller = widget.controller;
    final error = widget.error;
    final onChanged = widget.onChanged;
    final onNew = widget.onNew;
    final query = widget.query;
    List<Customer>? results;
    if (query.trim().length >= 2) {
      final async = ref.watch(customerSearchProvider(query.trim()));
      if (async.hasValue) _last = async.value;
      results = _last;
    } else {
      _last = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('cust-search'),
          controller: controller,
          onChanged: onChanged,
          inputFormatters: const [LatinDigitsFormatter()],
          decoration: InputDecoration(
            hintText: t.cSearch,
            prefixIcon: const Icon(Icons.search),
            enabledBorder: error
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 8),
        if (results != null)
          for (final cu in results)
            InkWell(
              key: Key('cust-${cu.id}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () =>
                  ref.read(newReceptionProvider.notifier).selectCustomer(cu),
              child: Container(
                margin: const EdgeInsetsDirectional.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: _card(context),
                child: Row(
                  children: [
                    _Avatar(cu.name),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cu.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          RefText(
                            formatPhone(cu.phone),
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                          Text(
                            placeText(context, cu.wilaya, cu.commune),
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        if (results != null && results.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 8),
            child: Text(t.none),
          ),
        OutlinedButton.icon(
          key: const Key('new-customer'),
          onPressed: onNew,
          icon: const Icon(Icons.add, size: 18),
          label: Text(t.newClient),
        ),
      ],
    );
  }
}

class _SelectedCustomer extends ConsumerWidget {
  const _SelectedCustomer({required this.customer, required this.notice});
  final Customer customer;
  final bool notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice)
          Container(
            key: const Key('dup-hint'),
            margin: const EdgeInsetsDirectional.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.status(DisplayStatus.toResend).bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.status(DisplayStatus.toResend).fg),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: c.status(DisplayStatus.toResend).fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.dupPh(customer.name),
                    style: TextStyle(
                      fontSize: 12,
                      color: c.status(DisplayStatus.toResend).fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          key: const Key('selected-customer'),
          padding: const EdgeInsets.all(12),
          decoration: _card(context, border: c.status(DisplayStatus.ready).fg),
          child: Row(
            children: [
              _Avatar(customer.name),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    RefText(
                      formatPhone(customer.phone),
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                    Text(
                      placeText(context, customer.wilaya, customer.commune),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('change-customer'),
                onPressed: ref
                    .read(newReceptionProvider.notifier)
                    .clearCustomer,
                child: Text(t.change),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NewCustomerForm extends ConsumerStatefulWidget {
  const _NewCustomerForm({required this.state});
  final NewReceptionState state;

  @override
  ConsumerState<_NewCustomerForm> createState() => _NewCustomerFormState();
}

class _NewCustomerFormState extends ConsumerState<_NewCustomerForm> {
  late final _name = TextEditingController(text: widget.state.name);
  late final _phone = TextEditingController(text: widget.state.phone);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final lang = Localizations.localeOf(context).languageCode;
    final s = widget.state;
    final ctl = ref.read(newReceptionProvider.notifier);
    final bad = s.showErrors;
    final existing = s.phoneDigits.length == 10
        ? ref.watch(customerByPhoneProvider(s.phoneDigits)).value
        : null;
    final list = communes[s.wilaya] ?? const <Commune>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('nc-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          onChanged: ctl.setName,
          decoration: InputDecoration(
            labelText: '${t.fName} *',
            hintText: 'Kamel Touati',
            errorText: bad && !s.nameOk ? t.errReq : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('nc-phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          inputFormatters: const [LatinDigitsFormatter()],
          onChanged: ctl.setPhone,
          decoration: InputDecoration(
            labelText: '${t.fPhone} *',
            hintText: '05 / 06 / 07 …',
            errorText: bad && !s.phoneOk ? t.errReq : null,
          ),
        ),
        if (existing != null)
          Container(
            key: const Key('dup-pick'),
            margin: const EdgeInsetsDirectional.only(top: 8),
            padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
            decoration: BoxDecoration(
              color: c.status(DisplayStatus.toResend).bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.status(DisplayStatus.toResend).fg),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: c.status(DisplayStatus.toResend).fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.dupPh(existing.name),
                    style: TextStyle(
                      fontSize: 12,
                      color: c.status(DisplayStatus.toResend).fg,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('dup-use'),
                  onPressed: () => ctl.selectCustomer(existing),
                  child: Text(t.useIt),
                ),
              ],
            ),
          ),
        SwitchListTile(
          key: const Key('nc-wa'),
          contentPadding: EdgeInsets.zero,
          value: s.hasWhatsapp,
          onChanged: ctl.setWhatsapp,
          title: Text(t.fWa),
        ),
        Text('${t.fWil} *', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          key: const Key('nc-wilaya'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 16, label: Text('16 · ${t.wilaya16}')),
            ButtonSegment(value: 35, label: Text('35 · ${t.wilaya35}')),
          ],
          selected: {s.wilaya},
          onSelectionChanged: (v) => ctl.setWilaya(v.first),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey('nc-commune-${s.wilaya}'),
          initialValue: s.communeOk ? s.commune : null,
          isExpanded: true,
          hint: Text(t.pickCom),
          decoration: InputDecoration(
            labelText: '${t.fCom} *',
            errorText: bad && !s.communeOk ? t.errReq : null,
          ),
          items: [
            for (final c in list)
              DropdownMenuItem(
                value: c.fr,
                child: Text(_communeLabel(c, lang)),
              ),
          ],
          onChanged: (v) => v == null ? null : ctl.setCommune(v),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: ctl.backToSearch,
            child: Text(t.backSearch),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- lines

class _LineCard extends ConsumerStatefulWidget {
  const _LineCard({
    super.key,
    required this.index,
    required this.line,
    required this.canRemove,
    required this.showErrors,
  });
  final int index;
  final LineState line;
  final bool canRemove;
  final bool showErrors;

  @override
  ConsumerState<_LineCard> createState() => _LineCardState();
}

class _LineCardState extends ConsumerState<_LineCard> {
  late final _ref = TextEditingController(text: widget.line.ref);
  late final _fault = TextEditingController(text: widget.line.fault);
  Timer? _debounce;
  String _suggestQuery = '';
  List<String> _lastSuggestions = const [];
  bool _photoBusy = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ref.dispose();
    _fault.dispose();
    super.dispose();
  }

  void _onRef(String v) {
    final up = latinDigits(v).toUpperCase();
    if (up != v) {
      _ref.value = TextEditingValue(
        text: up,
        selection: TextSelection.collapsed(offset: up.length),
      );
    }
    ref.read(newReceptionProvider.notifier).setRef(widget.line.id, up);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _suggestQuery = up.trim());
    });
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(AppLocalizations.of(ctx).photoCamera),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              key: const Key('photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(AppLocalizations.of(ctx).photoGallery),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final generic = AppLocalizations.of(context).errGeneric;
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      setState(() => _photoBusy = true);
      final bytes = await ref.read(photoStoreProvider).compress(file.path);
      if (mounted) {
        ref.read(newReceptionProvider.notifier).setPhoto(widget.line.id, bytes);
      }
    } catch (e, st) {
      debugPrint('$e\n$st');
      messenger.showSnackBar(SnackBar(content: Text(generic)));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final i = widget.index;
    final line = widget.line;
    final ctl = ref.read(newReceptionProvider.notifier);
    final faults = [t.faultNoStart, t.faultBattery, t.faultMechanism, t.faultBoard, t.faultCharger];
    if (_suggestQuery.isEmpty) {
      _lastSuggestions = const [];
    } else {
      // Keep the previous suggestions while the next ones load.
      final async = ref.watch(productRefSuggestProvider(_suggestQuery));
      if (async.hasValue) _lastSuggestions = async.value!;
    }
    final suggestions = _lastSuggestions;
    final shown = suggestions
        .where((r) => r != line.ref.trim().toUpperCase())
        .toList();
    final refBad = widget.showErrors && !line.refOk;

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _card(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: c.accentSoft,
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    color: c.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t.lineN('${i + 1}'),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (widget.canRemove)
                TextButton(
                  key: Key('remove-line-$i'),
                  onPressed: () => ctl.removeLine(line.id),
                  child: Text(t.remove),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: Key('line-ref-$i'),
                  controller: _ref,
                  textDirection: TextDirection.ltr,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: const [LatinDigitsFormatter()],
                  autocorrect: false,
                  onChanged: _onRef,
                  style: const TextStyle(
                    fontFamily: AppTheme.mono,
                    fontFamilyFallback: AppTheme.monoFallback,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    labelText: '${t.fRef} *',
                    hintText: 'DCD-771',
                    errorText: refBad ? t.errReq : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.fQty, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 6),
                  _Stepper(
                    index: i,
                    qty: line.qty,
                    onDec: () => ctl.changeQty(line.id, -1),
                    onInc: () => ctl.changeQty(line.id, 1),
                  ),
                ],
              ),
            ],
          ),
          if (shown.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final r in shown)
                    ActionChip(
                      key: Key('suggest-$r'),
                      label: RefText(r, style: const TextStyle(fontSize: 12.5)),
                      onPressed: () {
                        _ref.text = r;
                        ctl.setRef(line.id, r);
                        setState(() => _suggestQuery = '');
                      },
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: Key('line-fault-$i'),
                  controller: _fault,
                  minLines: 2,
                  maxLines: 3,
                  onChanged: (v) => ctl.setFault(line.id, v),
                  decoration: InputDecoration(
                    labelText: '${t.fFault} (${t.optional})',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _PhotoBox(
                index: i,
                photo: line.photo,
                busy: _photoBusy,
                label: t.fPhoto,
                onTap: _pickPhoto,
                onRemove: () => ctl.setPhoto(line.id, null),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in faults)
                ActionChip(
                  key: Key('fault-$i-$f'),
                  label: Text(f, style: const TextStyle(fontSize: 12.5)),
                  onPressed: () => _fault.text = ctl.addFault(line.id, f),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.index,
    required this.qty,
    required this.onDec,
    required this.onInc,
  });
  final int index;
  final int qty;
  final VoidCallback onDec;
  final VoidCallback onInc;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('qty-dec-$index'),
              tooltip: '−',
              onPressed: onDec,
              icon: const Icon(Icons.remove),
            ),
            SizedBox(
              width: 34,
              child: Text(
                '$qty',
                key: Key('qty-$index'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppTheme.mono,
                  fontFamilyFallback: AppTheme.monoFallback,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
            IconButton(
              key: Key('qty-inc-$index'),
              tooltip: '+',
              onPressed: onInc,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoBox extends StatelessWidget {
  const _PhotoBox({
    required this.index,
    required this.photo,
    required this.busy,
    required this.label,
    required this.onTap,
    required this.onRemove,
  });
  final int index;
  final Uint8List? photo;
  final bool busy;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          if (busy)
            Container(
              key: Key('photo-busy-$index'),
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            )
          else if (photo == null)
            InkWell(
              key: Key('photo-$index'),
              onTap: onTap,
              borderRadius: BorderRadius.circular(11),
              child: Container(
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: c.line),
                ),
                child: Icon(Icons.photo_camera_outlined, color: c.muted),
              ),
            )
          else
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image.memory(
                    photo!,
                    key: Key('photo-thumb-$index'),
                    width: 86,
                    height: 64,
                    cacheWidth: 172,
                    fit: BoxFit.cover,
                  ),
                ),
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: InkWell(
                    key: Key('photo-remove-$index'),
                    onTap: onRemove,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(3),
                      child: const Icon(
                        Icons.close,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
