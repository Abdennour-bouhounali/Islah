import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../l10n/app_localizations.dart';
import '../data/providers.dart';
import '../models/ticket_status.dart';

/// A strip shown while the phone is offline ("your work is kept and sent
/// later") or while queued writes are still on their way. Nothing otherwise.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, this.safeTop = false});

  /// Keeps the text below the status bar when the strip is the first thing on screen.
  final bool safeTop;

  /// Whether there is something to say.
  static bool visible(WidgetRef ref) {
    final online = ref.watch(onlineProvider).value ?? true;
    final pending = ref.watch(pendingWritesProvider).value ?? 0;
    return !online || pending > 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).value ?? true;
    final pending = ref.watch(pendingWritesProvider).value ?? 0;
    if (online && pending == 0) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final color = c.status(DisplayStatus.toResend);
    return Material(
      key: const Key('offline-banner'),
      color: color.bg,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(14, 8 + (safeTop ? MediaQuery.paddingOf(context).top : 0), 14, 8),
        child: Row(
          children: [
            Icon(online ? Icons.cloud_upload_outlined : Icons.cloud_off_outlined, size: 18, color: color.fg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!online)
                    Text(l.offBanner, style: TextStyle(fontSize: 12.5, height: 1.4, color: color.fg)),
                  if (pending > 0)
                    Text(
                      l.offPending(pending),
                      key: const Key('offline-pending'),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color.fg),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Puts the [OfflineBanner] above every screen of the app (`MaterialApp.builder`).
/// The tree keeps the same shape whether the strip shows or not, so the
/// navigator below is never rebuilt from scratch.
class OfflineFrame extends ConsumerWidget {
  const OfflineFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = OfflineBanner.visible(ref);
    final media = MediaQuery.of(context);
    return Column(
      children: [
        const OfflineBanner(safeTop: true),
        Expanded(
          child: MediaQuery(
            // The strip already covers the status bar.
            data: shown ? media.removePadding(removeTop: true) : media,
            child: child,
          ),
        ),
      ],
    );
  }
}
