import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/unlock_text.dart';
import '../../services/storage/entities/photo_entity.dart';
import '../../state/providers.dart';
import 'timeline_view_model.dart';
import 'unlocked_photo_image.dart';

class SlideshowView extends ConsumerWidget {
  final List<PhotoEntity> photos;

  const SlideshowView({super.key, required this.photos});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = unlockedPhotos(photos);
    if (unlocked.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60, horizontal: 22),
        child: Center(
          child: Text(
            'No unlocked photos yet.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: AppColors.inkFaint,
            ),
          ),
        ),
      );
    }

    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    final firstCaptureAt = photos
        .map((p) => p.capturedAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final index = state.slideIndex % unlocked.length;
    final photo = unlocked[index];

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 40),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 340,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  UnlockedPhotoImage(key: ValueKey(photo.id), photo: photo),
                  Container(
                    alignment: Alignment.bottomLeft,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          AppColors.ink.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                    child: Text(
                      dayLabel(photo, firstCaptureAt),
                      style: const TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RoundIconButton(
                icon: Icons.chevron_left,
                onTap: () => notifier.prevSlide(unlocked.length),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => notifier.toggleAutoplay(unlocked.length),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: state.autoplay ? AppColors.panel : AppColors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    state.autoplay ? 'Pause' : 'Play',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: state.autoplay ? AppColors.ink : Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              _RoundIconButton(
                icon: Icons.chevron_right,
                onTap: () => notifier.nextSlide(unlocked.length),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(unlocked.length, (i) {
              return GestureDetector(
                onTap: () => notifier.jumpToSlide(i),
                child: Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == index ? AppColors.accent : AppColors.hairline,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: AppColors.panel,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: AppColors.ink),
      ),
    );
  }
}
