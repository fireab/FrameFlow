import 'dart:typed_data';

import 'package:gal/gal.dart';

/// The one deliberate exception to "decrypted bytes never touch disk"
/// (see `UnlockedPhotoImage`'s doc comment) — a user explicitly choosing
/// to export an already-unlocked photo to their device's own gallery.
/// `gal` handles the Android/iOS gallery-write permission prompt
/// internally; [GalException] propagates up for the caller to surface.
class GalleryExportService {
  Future<void> saveImage(Uint8List bytes, {required String filename}) {
    return Gal.putImageBytes(bytes, name: filename);
  }
}
