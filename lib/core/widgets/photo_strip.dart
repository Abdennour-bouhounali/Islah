import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../l10n/app_localizations.dart';
import '../data/contracts.dart';

/// Most photos one strip accepts.
const int maxPhotos = 8;

/// Asks camera or gallery, then returns the picked images compressed by [store]
/// (WebP, <= 100 KB each). The camera gives one photo; the gallery up to [limit].
///
/// [setBusy] is true while compressing. Returns an empty list when the user
/// cancels or something failed (a snackbar then explains it). [picker] is for tests.
Future<List<Uint8List>> pickPhotos({
  required BuildContext context,
  required PhotoStore store,
  required ValueChanged<bool> setBusy,
  int limit = maxPhotos,
  ImagePicker? picker,
}) async {
  if (limit < 1) return const [];
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('photo-camera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(AppLocalizations.of(sheet).photoCamera),
            onTap: () => Navigator.of(sheet).pop(ImageSource.camera),
          ),
          ListTile(
            key: const Key('photo-gallery'),
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(AppLocalizations.of(sheet).photoGallery),
            onTap: () => Navigator.of(sheet).pop(ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return const [];
  final messenger = ScaffoldMessenger.of(context);
  final generic = AppLocalizations.of(context).errGeneric;
  final p = picker ?? ImagePicker();
  try {
    final List<XFile> files;
    if (source == ImageSource.camera || limit == 1) {
      final f = await p.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      files = [?f];
    } else {
      files = await p.pickMultiImage(maxWidth: 1600, imageQuality: 85, limit: limit);
    }
    if (files.isEmpty || !context.mounted) return const [];
    setBusy(true);
    try {
      return [for (final f in files.take(limit)) await store.compress(f.path)];
    } finally {
      if (context.mounted) setBusy(false);
    }
  } catch (e, st) {
    debugPrint('photo pick failed: $e\n$st');
    messenger.showSnackBar(SnackBar(content: Text(generic)));
    return const [];
  }
}

/// Thumbnails of [photos], each with a remove button, then an "add" tile
/// (hidden once [maxPhotos] is reached). Keys: `$keyPrefix-add`,
/// `$keyPrefix-busy`, `$keyPrefix-thumb-$i`, `$keyPrefix-remove-$i`.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({
    super.key,
    required this.keyPrefix,
    required this.photos,
    required this.busy,
    required this.onAdd,
    required this.onRemove,
    this.width = 86,
    this.height = 64,
  });

  final String keyPrefix;
  final List<Uint8List> photos;
  final bool busy;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = AppLocalizations.of(context);
    final radius = BorderRadius.circular(11);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < photos.length; i++)
          Stack(
            children: [
              ClipRRect(
                borderRadius: radius,
                child: Image.memory(
                  photos[i],
                  key: Key('$keyPrefix-thumb-$i'),
                  width: width,
                  height: height,
                  cacheWidth: (width * 2).round(),
                  fit: BoxFit.cover,
                ),
              ),
              PositionedDirectional(
                top: 0,
                end: 0,
                child: Tooltip(
                  message: t.photoRemove,
                  child: InkWell(
                    key: Key('$keyPrefix-remove-$i'),
                    onTap: () => onRemove(i),
                    child: Container(
                      decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(3),
                      child: const Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (busy)
          Container(
            key: Key('$keyPrefix-busy'),
            width: width,
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.surface2, borderRadius: radius),
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          )
        else if (photos.length < maxPhotos)
          InkWell(
            key: Key('$keyPrefix-add'),
            onTap: onAdd,
            borderRadius: radius,
            child: Container(
              width: width,
              height: height,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: radius,
                border: Border.all(color: c.line),
              ),
              child: Icon(
                photos.isEmpty ? Icons.photo_camera_outlined : Icons.add_a_photo_outlined,
                color: c.muted,
              ),
            ),
          ),
      ],
    );
  }
}
