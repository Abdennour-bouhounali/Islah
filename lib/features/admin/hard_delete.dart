import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/admin_delete.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../l10n/app_localizations.dart';

/// Whether the signed-in user may delete permanently.
bool isAdminOf(WidgetRef ref) => ref.watch(currentUserProvider)?.isAdmin ?? false;

/// The warning before a permanent deletion: what goes, that it cannot be
/// undone, and that the journal keeps a trace. True when confirmed.
Future<bool> showHardDeleteWarning(BuildContext context, String message) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) {
      final l = AppLocalizations.of(sheet);
      final theme = Theme.of(sheet);
      final red = theme.colorScheme.error;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: red),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l.hdWarnTitle, style: theme.textTheme.titleLarge)),
                ],
              ),
              const SizedBox(height: 10),
              Text(message, key: const Key('hd-message'), style: const TextStyle(height: 1.5)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsetsDirectional.all(10),
                decoration: BoxDecoration(color: red.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: Text(l.hdWarn, style: TextStyle(color: red, fontSize: 13, height: 1.5)),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  key: const Key('hd-confirm'),
                  style: FilledButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white),
                  onPressed: () => Navigator.of(sheet).pop(true),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: Text(l.hdDelete),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(
                  key: const Key('hd-cancel'),
                  onPressed: () => Navigator.of(sheet).pop(false),
                  child: Text(l.cancel),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return ok ?? false;
}

/// Warns with [message], then runs [delete] with the admin delete service.
/// Shows the result in a snackbar; returns true when the item is gone.
Future<bool> confirmHardDelete(
  BuildContext context,
  String message,
  Future<void> Function(AdminDelete service, Actor by) delete,
) async {
  if (!await showHardDeleteWarning(context, message) || !context.mounted) return false;
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  String text;
  var ok = false;
  try {
    await delete(container.read(adminDeleteProvider), container.read(actorProvider));
    ok = true;
    text = l.hdDone;
    try {
      container.invalidate(statusCountsProvider);
    } catch (_) {}
  } on WorkflowError catch (e, st) {
    debugPrint('$e\n$st');
    text = e.detail == bonBusyDetail ? l.hdBonBusy : l.errGeneric;
  } on FirebaseException catch (e, st) {
    debugPrint('$e\n$st');
    text = e.code == 'unavailable' ? l.errNetwork : l.errGeneric;
  } catch (e, st) {
    debugPrint('$e\n$st');
    text = l.errGeneric;
  }
  messenger.showSnackBar(SnackBar(content: Text(text)));
  return ok;
}

/// The red "delete permanently" icon of an app bar.
class HardDeleteButton extends StatelessWidget {
  const HardDeleteButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: AppLocalizations.of(context).hdDelete,
        icon: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
        onPressed: onPressed,
      );
}
