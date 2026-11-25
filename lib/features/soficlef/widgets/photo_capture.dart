
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/data/contracts.dart';
import '../../../l10n/app_localizations.dart';

/// Lets the user take or choose a photo of the paper bon and compresses it.
///
/// [setBusy] is called with true while the picker result is being compressed, so
/// the caller can show a progress indicator. Returns null when the user cancels
/// or when something failed (a snackbar then explains it). [picker] is for tests.
Future<Uint8List?> captureBonPhoto({
  required BuildContext context,
  required PhotoStore store,
  required ValueChanged<bool> setBusy,
  ImagePicker? picker,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(AppLocalizations.of(sheet).photoCamera),
            onTap: () => Navigator.of(sheet).pop(ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(AppLocalizations.of(sheet).photoGallery),
            onTap: () => Navigator.of(sheet).pop(ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  final messenger = ScaffoldMessenger.of(context);
  final generic = AppLocalizations.of(context).errGeneric;
  try {
    final file = await (picker ?? ImagePicker()).pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;
    if (!context.mounted) return null;
    setBusy(true);
    try {
      return await store.compress(file.path);
    } finally {
      if (context.mounted) setBusy(false);
    }
  } catch (e, st) {
    debugPrint('photo capture failed: $e\n$st');
    messenger.showSnackBar(SnackBar(content: Text(generic)));
    return null;
  }
}
