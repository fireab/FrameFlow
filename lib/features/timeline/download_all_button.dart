import 'package:flutter/material.dart';
import 'package:gal/gal.dart';

import '../../app/service_locator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/photo_filename.dart';
import '../../services/export/gallery_export_service.dart';
import '../../services/storage/entities/photo_entity.dart';
import 'unlocked_photo_image.dart';

/// A single "grab everything currently unlocked" action rather than a full
/// multi-select mode — covers the common "back this up externally" case
/// without the UI weight of per-photo selection.
class DownloadAllButton extends StatefulWidget {
  final List<PhotoEntity> unlockedPhotos;

  const DownloadAllButton({super.key, required this.unlockedPhotos});

  @override
  State<DownloadAllButton> createState() => _DownloadAllButtonState();
}

class _DownloadAllButtonState extends State<DownloadAllButton> {
  bool _downloading = false;
  int _done = 0;

  Future<void> _downloadAll() async {
    if (_downloading) return;
    final photos = widget.unlockedPhotos;
    setState(() {
      _downloading = true;
      _done = 0;
    });

    final exporter = getIt<GalleryExportService>();
    var saved = 0;
    var permissionDenied = false;
    for (final photo in photos) {
      try {
        final bytes = await loadDecryptedPhotoBytes(photo);
        await exporter.saveImage(
          bytes,
          filename: photoExportFilename(photo.capturedAt),
        );
        saved++;
      } on GalException {
        permissionDenied = true;
        break; // every subsequent attempt would fail the same way
      } catch (_) {
        // Skip this one, keep going — one bad photo shouldn't abort the
        // rest of an otherwise-successful batch.
      }
      if (mounted) setState(() => _done = saved);
    }

    if (!mounted) return;
    setState(() => _downloading = false);
    final message = permissionDenied
        ? "Couldn't save — check Photos permission"
        : saved == photos.length
        ? 'Saved $saved photo${saved == 1 ? '' : 's'} to Photos'
        : 'Saved $saved of ${photos.length} photos to Photos';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.unlockedPhotos.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
      child: Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          onTap: _downloadAll,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_downloading)
                const SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.accent,
                  ),
                )
              else
                const Icon(
                  Icons.download_outlined,
                  size: 14,
                  color: AppColors.accent,
                ),
              const SizedBox(width: 6),
              Text(
                _downloading
                    ? 'Downloading $_done/${widget.unlockedPhotos.length}…'
                    : 'Download all (${widget.unlockedPhotos.length})',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
