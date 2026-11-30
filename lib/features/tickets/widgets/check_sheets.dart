import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// "Still broken": asks what is wrong. The note is optional.
/// Returns the trimmed note ('' when empty), or null when dismissed.
Future<String?> showKoSheet(BuildContext context) {
  final l = AppLocalizations.of(context);
  return _showNoteSheet(
    context,
    title: l.tKo,
    subtitle: l.koS,
    label: l.fWhat,
    required: false,
    destructive: true,
  );
}

/// Cancel a ticket the customer took back: the reason is required.
Future<String?> showCancelSheet(BuildContext context) {
  final l = AppLocalizations.of(context);
  return _showNoteSheet(
    context,
    title: l.tCancelFile,
    subtitle: l.cancelS,
    label: l.fReason,
    required: true,
    destructive: true,
  );
}

/// The customer brought a delivered device back: the reason is required.
Future<String?> showReopenSheet(BuildContext context) {
  final l = AppLocalizations.of(context);
  return _showNoteSheet(
    context,
    title: l.tReopen,
    subtitle: l.reopenS,
    label: l.fReason,
    required: true,
    destructive: true,
  );
}

/// Send a `not_repaired` / `hg` device again: confirmation with an optional reason.
Future<String?> showResendSheet(BuildContext context) {
  final l = AppLocalizations.of(context);
  return _showNoteSheet(
    context,
    title: l.aResend,
    subtitle: l.resendS,
    label: l.fNote,
    required: false,
    destructive: false,
  );
}

Future<String?> _showNoteSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String label,
  required bool required,
  required bool destructive,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _NoteSheet(
      title: title,
      subtitle: subtitle,
      label: label,
      required: required,
      destructive: destructive,
    ),
  );
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({
    required this.title,
    required this.subtitle,
    required this.label,
    required this.required,
    required this.destructive,
  });

  final String title;
  final String subtitle;
  final String label;
  final bool required;
  final bool destructive;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _ctrl = TextEditingController();
  bool _error = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _ctrl.text.trim();
    if (widget.required && v.isEmpty) {
      setState(() => _error = true);
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(widget.subtitle),
            const SizedBox(height: 14),
            TextField(
              key: const Key('sheet-note'),
              controller: _ctrl,
              minLines: 3,
              maxLines: 4,
              onChanged: (_) {
                if (_error) setState(() => _error = false);
              },
              decoration: InputDecoration(
                labelText: widget.required ? '${widget.label} *' : widget.label,
                errorText: _error ? l.errReq : null,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('sheet-confirm'),
                style: widget.destructive ? FilledButton.styleFrom(backgroundColor: theme.colorScheme.error) : null,
                onPressed: _submit,
                child: Text(l.confirm),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: TextButton(
                key: const Key('sheet-dismiss'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.cancel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
