import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/data/providers.dart';
import '../../../core/models/ticket.dart';
import '../../../core/widgets/ref_text.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/app_localizations.dart';
import 'cycle_card.dart' show fmtDateTime;

/// A quick look at one device without leaving the current screen (e.g. while
/// choosing what goes to SOFICLEF): reference, number, customer, fault, photos.
Future<void> showTicketDetails(BuildContext context, Ticket ticket) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _DetailsSheet(ticket: ticket),
  );
}

class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final t = ticket;
    final muted = TextStyle(color: c.muted, fontSize: 13);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          key: const Key('ticket-details'),
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: RefText(t.productRef, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                  StatusPill(t.display),
                ],
              ),
              const SizedBox(height: 4),
              Row(children: [RefText(t.number, style: muted.copyWith(fontWeight: FontWeight.w600))]),
              const SizedBox(height: 12),
              _Line(icon: Icons.person_outline, child: Text(t.customer.name, style: const TextStyle(fontWeight: FontWeight.w600))),
              _Line(icon: Icons.call_outlined, child: RefText(formatPhone(t.customer.phone), style: muted)),
              _Line(icon: Icons.event_outlined, child: Text(l.recvOn(fmtDateTime(t.receivedAt)), style: muted)),
              if (t.cycleCount > 0)
                _Line(icon: Icons.sync, child: Text(l.cycleN('${t.cycleCount}'), style: muted)),
              if (t.fault != null && t.fault!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(l.fFault, style: muted),
                const SizedBox(height: 2),
                Text(t.fault!, key: const Key('details-fault'), style: const TextStyle(height: 1.5)),
              ],
              const SizedBox(height: 12),
              if (t.photoIds.isEmpty)
                Text(l.noPhotos, style: muted)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final id in t.photoIds) _Photo(photoId: id)],
                ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  key: const Key('details-open'),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(l.openFile),
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.push(Routes.ticket(t.id));
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.child});
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(bottom: 6),
        child: Row(
          children: [
            Icon(icon, size: 17, color: context.colors.muted),
            const SizedBox(width: 8),
            Flexible(child: child),
          ],
        ),
      );
}

/// A large thumbnail from `photos/{id}`; tap shows it full screen.
class _Photo extends ConsumerStatefulWidget {
  const _Photo({required this.photoId});
  final String photoId;

  @override
  ConsumerState<_Photo> createState() => _PhotoState();
}

class _PhotoState extends ConsumerState<_Photo> {
  late final Future<Uint8List?> _bytes = ref.read(photoStoreProvider).load(widget.photoId);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snap) {
        final bytes = snap.data;
        return InkWell(
          key: Key('details-photo-${widget.photoId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: bytes == null
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                      body: Center(child: InteractiveViewer(child: Image.memory(bytes))),
                    ),
                  )),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 104,
              height: 104,
              child: bytes == null
                  ? ColoredBox(
                      color: c.surface2,
                      child: snap.connectionState == ConnectionState.done
                          ? Icon(Icons.broken_image_outlined, color: c.muted)
                          : const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
                    )
                  : Image.memory(bytes, fit: BoxFit.cover, cacheWidth: 312),
            ),
          ),
        );
      },
    );
  }
}
