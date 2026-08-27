import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/app_toast.dart';
import '../../services/storage/entities/photo_entity.dart';
import '../../state/providers.dart';
import 'download_all_button.dart';
import 'photo_tile.dart';
import 'photo_viewer_screen.dart';
import 'timeline_view_model.dart';

class GalleryView extends ConsumerWidget {
  final List<PhotoEntity> photos;

  const GalleryView({super.key, required this.photos});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    final toast = ref.watch(appNotifierProvider.select((s) => s.toast));
    final currentWorkoutCount =
        ref.watch(workoutCountProvider).valueOrNull ?? 0;
    final firstCaptureAt = photos.isEmpty
        ? DateTime.now()
        : photos
              .map((p) => p.capturedAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);
    final unlocked = unlockedPhotos(photos);

    return Column(
      children: [
        DownloadAllButton(unlockedPhotos: unlocked),
        Expanded(
          child: Stack(
            children: [
              GridView.builder(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 90),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: photos.length,
                itemBuilder: (context, index) {
                  final photo = photos[index];
                  return PhotoTile(
                    photo: photo,
                    firstCaptureAt: firstCaptureAt,
                    index: index,
                    currentWorkoutCount: currentWorkoutCount,
                    onTapLocked: () => notifier.photoTapLocked(photo),
                    onTapUnlocked: photo.isLocked
                        ? null
                        : () {
                            final unlockedIndex = unlocked.indexWhere(
                              (p) => p.id == photo.id,
                            );
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PhotoViewerScreen(
                                  photos: unlocked,
                                  initialIndex: unlockedIndex < 0
                                      ? 0
                                      : unlockedIndex,
                                  firstCaptureAt: firstCaptureAt,
                                ),
                              ),
                            );
                          },
                  );
                },
              ),
              AppToast(text: toast),
            ],
          ),
        ),
      ],
    );
  }
}
