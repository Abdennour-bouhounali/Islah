// SoficlefAgentPicker: choose a SOFICLEF agent seen before, or type a new one.
//
// API (kept small on purpose, reused by the send and return wizards):
//   SoficlefAgentPicker(
//     value:     SoficlefAgent?         // current choice; used to prefill when the widget is built
//     onChanged: ValueChanged<SoficlefAgent?>
//     hasError:  bool                   // highlight the fields (default false)
//   )
// `onChanged` yields:
//   * a previous agent, as read from `soficlefAgentsProvider` (non-empty id);
//   * a new agent (EMPTY id) once the full name and a phone of at least 9 digits
//     are filled in; the phone is returned as digits only. The full name is
//     stored in `firstName` with an empty `lastName` (one field, like a client);
//   * null while nothing is chosen or the new agent is incomplete.
// The picker never writes anything: the service saves a new agent (empty id).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/data/queries.dart';
import '../../../core/models/people.dart';
import '../../../core/widgets/ref_text.dart';
import '../../../l10n/app_localizations.dart';
import 'input_formatters.dart';

class SoficlefAgentPicker extends ConsumerStatefulWidget {
  const SoficlefAgentPicker({super.key, required this.value, required this.onChanged, this.hasError = false});

  final SoficlefAgent? value;
  final ValueChanged<SoficlefAgent?> onChanged;
  final bool hasError;

  @override
  ConsumerState<SoficlefAgentPicker> createState() => _SoficlefAgentPickerState();
}

const _newKey = '__new__';

class _SoficlefAgentPickerState extends ConsumerState<SoficlefAgentPicker> {
  late String? _choice; // agent id, _newKey, or null
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    final v = widget.value;
    if (v == null) {
      _choice = null;
    } else if (v.id.isEmpty) {
      _choice = _newKey;
      _name.text = v.fullName;
      _phone.text = v.phone;
    } else {
      _choice = v.id;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _emitNew() {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final ok = name.isNotEmpty && digits.length >= 9;
    widget.onChanged(
      ok
          ? SoficlefAgent(id: '', firstName: name, lastName: '', phone: digits)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final agents = ref.watch(soficlefAgentsProvider).value ?? const <SoficlefAgent>[];
    final choice = (_choice == _newKey || agents.any((a) => a.id == _choice)) ? _choice : null;
    final errBorder = widget.hasError
        ? OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          // Re-created when the choice resolves (e.g. the agents list arrives after a prefill).
          key: ValueKey('agent-dropdown-$choice'),
          initialValue: choice,
          isExpanded: true,
          decoration: InputDecoration(labelText: '${t.fAgent} *', enabledBorder: errBorder, border: errBorder),
          items: [
            for (final a in agents)
              DropdownMenuItem(
                value: a.id,
                child: Row(
                  children: [
                    Flexible(child: Text(a.fullName, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 8),
                    RefText(formatPhone(a.phone), style: TextStyle(fontSize: 12, color: c.muted)),
                  ],
                ),
              ),
            DropdownMenuItem(value: _newKey, child: Text(t.newAgent)),
          ],
          onChanged: (v) {
            setState(() => _choice = v);
            if (v == _newKey) {
              _emitNew();
            } else {
              widget.onChanged(agents.where((a) => a.id == v).firstOrNull);
            }
          },
        ),
        if (choice == _newKey) ...[
          const SizedBox(height: 10),
          TextField(
            key: const Key('agent-name'),
            controller: _name,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: t.fName, enabledBorder: errBorder, border: errBorder),
            onChanged: (_) => _emitNew(),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('agent-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            inputFormatters: phoneFormatters,
            decoration: InputDecoration(labelText: t.fAphone, enabledBorder: errBorder, border: errBorder),
            onChanged: (_) => _emitNew(),
          ),
        ],
      ],
    );
  }
}
