import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../l10n/app_localizations.dart';

/// "Something went wrong" with a retry button (key `retry`). The one retry view of the app's screens.
/// [compact] renders a card for use inside a list; otherwise it is centred.
class RetryView extends StatelessWidget {
  const RetryView({super.key, required this.onRetry, this.message, this.compact = false});

  final VoidCallback onRetry;

  /// Defaults to the generic error text.
  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final text = message ?? l.errGeneric;
    final button = TextButton(key: const Key('retry'), onPressed: onRetry, child: Text(l.retry));
    if (compact) {
      return Container(
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(13)),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: c.muted),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
            button,
          ],
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            button,
          ],
        ),
      ),
    );
  }
}
