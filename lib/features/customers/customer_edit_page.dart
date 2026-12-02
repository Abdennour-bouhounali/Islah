import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/communes.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart' show customerByPhoneProvider;
import '../../core/data/search_index.dart' show normalizePhone;
import '../../core/models/people.dart';
import '../../core/widgets/bottom_action.dart';
import '../../core/widgets/phone_actions.dart' show LatinDigitsFormatter;
import '../../core/widgets/search_picker.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/retry_view.dart';
import 'customer_page.dart' show customerProvider;

/// Corrects a customer's name, phone, WhatsApp flag, wilaya and commune.
/// Same fields as the "new customer" block of the reception form.
class CustomerEditPage extends ConsumerWidget {
  const CustomerEditPage({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final cust = ref.watch(customerProvider(customerId));
    final cu = cust.value;
    if (cu != null) return _Form(key: ValueKey(cu.id), customer: cu);
    return Scaffold(
      appBar: AppBar(title: Text(t.tCedit)),
      body: cust.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) {
          debugPrint('$e\n$st');
          return RetryView(onRetry: () => ref.invalidate(customerProvider(customerId)));
        },
        data: (_) => Center(child: Text(t.none)),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({super.key, required this.customer});

  final Customer customer;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _name = TextEditingController(text: widget.customer.name);
  late final _phone = TextEditingController(text: widget.customer.phone);
  late bool _wa = widget.customer.hasWhatsapp;
  late int _wilaya = widget.customer.wilaya;
  late String _commune = widget.customer.commune;
  bool _showErrors = false;
  bool _busy = false;
  String? _formErr;

  static final _phoneShape = RegExp(r'^[0-9]{9,10}$');

  String get _digits => normalizePhone(_phone.text);
  bool get _nameOk => _name.text.trim().isNotEmpty;
  bool get _phoneOk => _phoneShape.hasMatch(_digits);
  bool get _communeOk => (communes[_wilaya] ?? const <Commune>[]).any((c) => c.fr == _commune);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save(Customer? taken) async {
    if (_busy) return;
    setState(() {
      _showErrors = true;
      _formErr = null;
    });
    if (!_nameOk || !_phoneOk || !_communeOk || taken != null) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final editor = ref.read(customerEditorProvider);
    final by = ref.read(actorProvider);
    setState(() => _busy = true);
    try {
      await editor.update(
        by: by,
        customerId: widget.customer.id,
        input: CustomerInput(
          name: _name.text,
          phone: _digits,
          hasWhatsapp: _wa,
          wilaya: _wilaya,
          commune: _commune,
        ),
      );
      messenger.showSnackBar(SnackBar(content: Text(t.okSaved)));
      nav.maybePop();
    } catch (e, st) {
      debugPrint('$e\n$st');
      if (!mounted) return;
      if (e is WorkflowError && e.code == WorkflowErrorCode.phoneExists) {
        // Someone registered this phone meanwhile: the hint under the field says who.
        ref.invalidate(customerByPhoneProvider(_digits));
      }
      setState(() {
        _formErr = switch (e) {
          WorkflowError(code: WorkflowErrorCode.phoneExists) => null,
          WorkflowError(code: WorkflowErrorCode.notFound) => t.none,
          FirebaseException(code: 'unavailable') => t.errNetwork,
          _ => t.errGeneric,
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final list = communes[_wilaya] ?? const <Commune>[];
    // Another customer already registered with the typed phone.
    final found = _phoneOk && _digits != widget.customer.phone
        ? ref.watch(customerByPhoneProvider(_digits)).value
        : null;
    final taken = found != null && found.id != widget.customer.id ? found : null;
    final bad = _showErrors;

    return Scaffold(
      appBar: AppBar(title: Text(t.tCedit)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          TextField(
            key: const Key('ce-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: '${t.fName} *',
              errorText: bad && !_nameOk ? t.errReq : null,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('ce-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            inputFormatters: const [LatinDigitsFormatter()],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: '${t.fPhone} *',
              hintText: '05 / 06 / 07 …',
              errorText: taken != null
                  ? t.dupPh(taken.name)
                  : bad && !_phoneOk
                      ? t.errReq
                      : null,
            ),
          ),
          SwitchListTile(
            key: const Key('ce-wa'),
            contentPadding: EdgeInsets.zero,
            value: _wa,
            onChanged: (v) => setState(() => _wa = v),
            title: Text(t.fWa),
          ),
          Text('${t.fWil} *', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          SegmentedButton<int>(
            key: const Key('ce-wilaya'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 16, label: Text('16 · ${t.wilaya16}')),
              ButtonSegment(value: 35, label: Text('35 · ${t.wilaya35}')),
            ],
            selected: {_wilaya},
            onSelectionChanged: (v) => setState(() {
              if (v.first == _wilaya) return;
              _wilaya = v.first;
              _commune = '';
            }),
          ),
          const SizedBox(height: 12),
          SearchPickerField<String>(
            key: ValueKey('ce-commune-$_wilaya'),
            value: _communeOk ? _commune : null,
            label: '${t.fCom} *',
            hint: t.pickCom,
            searchHint: t.searchCommune,
            errorText: bad && !_communeOk ? t.errReq : null,
            subtitleLtr: false,
            items: [
              for (final c in list)
                PickerItem(
                  value: c.fr,
                  title: lang == 'ar' ? c.ar : c.fr,
                  subtitle: lang == 'ar' ? c.fr : c.ar,
                ),
            ],
            valueText: _communeOk
                ? list
                    .where((c) => c.fr == _commune)
                    .map((c) => lang == 'ar' ? '${c.ar} — ${c.fr}' : '${c.fr} — ${c.ar}')
                    .firstOrNull
                : null,
            onSelected: (v) => setState(() => _commune = v),
          ),
          if (_formErr != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 12),
              child: Text(
                _formErr!,
                key: const Key('ce-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: BottomAction(
              key: const Key('ce-save'),
              label: t.save,
              icon: Icons.check,
              busy: _busy,
              onPressed: () => _save(taken),
            ),
          ),
        ),
      ),
    );
  }
}
