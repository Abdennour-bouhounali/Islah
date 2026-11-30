import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

import 'contracts.dart';

/// Photos as WebP blobs in `photos/{id}.bytes` (free plan: no Cloud Storage).
/// Older photos may still be JPEG; both decode with `Image.memory`.
class FirestorePhotoStore implements PhotoStore {
  FirestorePhotoStore(this._db);

  final FirebaseFirestore _db;

  static const int maxSide = 1024;
  static const int maxBytes = 100 * 1024;
  static const List<int> _qualities = [80, 70, 60, 50, 40, 30, 20];

  @override
  Future<Uint8List> compress(String filePath) async {
    final (w, h) = await _dimensions(filePath);
    var longSide = math.min(maxSide, math.max(w, h));
    Uint8List? best;
    // Shrink the quality first; if even the lowest quality is too big, shrink the size.
    while (longSide >= 320) {
      // flutter_image_compress scales by max(1, min(w / minWidth, h / minHeight)).
      // Giving the SHORT side's target for both makes the scale long / longSide
      // whatever the EXIF orientation, so the long side ends <= longSide.
      final shortTarget = math.max(1, (longSide * math.min(w, h) / math.max(w, h)).floor());
      for (final q in _qualities) {
        final out = await FlutterImageCompress.compressWithFile(
          filePath,
          minWidth: shortTarget,
          minHeight: shortTarget,
          quality: q,
          format: CompressFormat.webp,
        );
        if (out == null) throw StateError('Could not compress $filePath');
        best = out;
        if (out.lengthInBytes <= maxBytes) return out;
      }
      longSide = (longSide * 0.75).floor();
    }
    return best!;
  }

  static Future<(int, int)> _dimensions(String filePath) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(await File(filePath).readAsBytes());
    try {
      final d = await ui.ImageDescriptor.encoded(buffer);
      final dims = (d.width, d.height);
      d.dispose();
      return dims;
    } finally {
      buffer.dispose();
    }
  }

  @override
  Future<Uint8List?> load(String photoId) async {
    final snap = await _db.collection(Col.photos).doc(photoId).get();
    final bytes = snap.data()?['bytes'];
    if (bytes is Blob) return bytes.bytes;
    if (bytes is Uint8List) return bytes;
    return null;
  }
}
