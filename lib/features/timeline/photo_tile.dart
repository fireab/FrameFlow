import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/unlock_text.dart';
import '../../services/storage/entities/photo_entity.dart';
import 'unlocked_photo_image.dart';

/// Locked-blur vs unlocked variants. Locked tiles never carry decrypted
/// bytes at all (SRS FR-6.2: block early fetch/decrypt entirely, not just
/// hide it in the UI) — they render a neutral placeholder underneath the
/// blur. Unlocked tiles show the real decrypted photo via
/// [UnlockedPhotoImage].
class PhotoTile extends StatelessWidget {
  final PhotoEntity photo;
  final DateTime firstCaptureAt;
  final int index;
  final int currentWorkoutCount;
  final VoidCallback? onTapLocked;
  final VoidCallback? onTapUnlocked;

  const PhotoTile({
    super.key,
    required this.photo,
    required this.firstCaptureAt,
    required this.index,
    required this.currentWorkoutCount,
    this.onTapLocked,
    this.onTapUnlocked,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: photo.isLocked ? onTapLocked : onTapUnlocked,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (photo.isLocked)
                _placeholderStripes(index)
              else
                UnlockedPhotoImage(key: ValueKey(photo.id), photo: photo),
              if (photo.isLocked)
                _LockedOverlay(
                  text: lockedTileText(photo, currentWorkoutCount),
                ),
              if (!photo.isLocked)
                _UnlockedOverlay(label: dayLabel(photo, firstCaptureAt)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _placeholderStripes(int index) {
    final pairs = index % 2 == 0
        ? [AppColors.hairline.withValues(alpha: 0.6), AppColors.panel]
        : [AppColors.info.withValues(alpha: 0.25), AppColors.panel];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pairs,
        ),
      ),
    );
  }
}

class _LockedOverlay extends StatelessWidget {
  final String text;
  const _LockedOverlay({required this.text});

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
      child: Container(
        color: AppColors.ink.withValues(alpha: 0.42),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _PadlockGlyph(),
            const SizedBox(height: 8),
            Text(
              text,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PadlockGlyph extends StatelessWidget {
  const _PadlockGlyph();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 23,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 5,
            left: 0,
            child: Container(
              width: 26,
              height: 18,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(
            top: -4,
            left: 5,
            child: Container(
              width: 16,
              height: 14,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 3,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  topRight: Radius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnlockedOverlay extends StatelessWidget {
  final String label;
  const _UnlockedOverlay({required this.label});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: 8,
          bottom: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.ink.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
