import 'package:flutter/material.dart';
import 'package:gal/gal.dart';

import '../../app/service_locator.dart';
import '../../core/utils/photo_filename.dart';
import '../../core/utils/unlock_text.dart';
import '../../services/export/gallery_export_service.dart';
import '../../services/storage/entities/photo_entity.dart';
import 'unlocked_photo_image.dart';

/// Full-screen swipeable viewer opened by tapping an unlocked tile in the
/// Gallery. [photos] is the unlocked-only subset (never includes locked
/// photos — this screen never has an opportunity to decrypt one early).
class PhotoViewerScreen extends StatefulWidget {
  final List<PhotoEntity> photos;
  final int initialIndex;
  final DateTime firstCaptureAt;

  const PhotoViewerScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
    required this.firstCaptureAt,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageController = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  bool _downloading = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _downloadCurrent(PhotoEntity photo) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    String message;
    try {
      final bytes = await loadDecryptedPhotoBytes(photo);
      await getIt<GalleryExportService>().saveImage(
        bytes,
        filename: photoExportFilename(photo.capturedAt),
      );
      message = 'Saved to Photos';
    } on GalException {
      message = "Couldn't save — check Photos permission";
    } catch (_) {
      message = "Couldn't save this photo";
    }
    if (!mounted) return;
    setState(() => _downloading = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.photos[_index];

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) {
              final photo = widget.photos[i];
              return InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: UnlockedPhotoImage(
                    key: ValueKey(photo.id),
                    photo: photo,
                    fit: BoxFit.contain,
                  ),
                ),
              );
            },
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${dayLabel(current, widget.firstCaptureAt)} · ${_index + 1}/${widget.photos.length}',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _downloadCurrent(current),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: _downloading
                            ? const Padding(
                                padding: EdgeInsets.all(9),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.download_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
