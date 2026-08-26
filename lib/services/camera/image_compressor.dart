import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

import '../../core/constants.dart';
import '../../core/errors/app_exceptions.dart';

/// SRS FR-4.2: compress a captured photo in-memory to safely under 15MB.
/// Native compression (libjpeg-turbo-class) is used rather than a pure-Dart
/// encoder for speed; quality steps down on retry only in the rare case the
/// first pass isn't enough — the 15MB ceiling is generous enough that this
/// almost always converges on the first attempt.
class ImageCompressor {
  static const List<int> _qualitySteps = [85, 65, 45];
  static const int _maxDimension = 2400;

  Future<Uint8List> compressUnderLimit(Uint8List originalBytes) async {
    for (final quality in _qualitySteps) {
      final compressed = await FlutterImageCompress.compressWithList(
        originalBytes,
        quality: quality,
        minWidth: _maxDimension,
        minHeight: _maxDimension,
        keepExif: false,
      );
      if (compressed.length <= AppConstants.compressedImageLimitBytes) {
        return compressed;
      }
    }
    throw const ImageTooLargeAfterCompressionException(
      'Could not compress the photo under the 15MB limit after 3 attempts.',
    );
  }
}
