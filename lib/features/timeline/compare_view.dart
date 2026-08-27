import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/unlock_text.dart';
import '../../services/storage/entities/photo_entity.dart';
import '../../state/providers.dart';
import 'compare_slider.dart';
import 'day_picker_sheet.dart';
import 'timeline_view_model.dart';
import 'unlocked_photo_image.dart';

class CompareView extends ConsumerWidget {
  final List<PhotoEntity> photos;

  const CompareView({super.key, required this.photos});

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
    final beforeIndex = state.compareBeforeIndex.clamp(0, unlocked.length - 1);
    final afterIndex = state.compareAfterIndex.clamp(0, unlocked.length - 1);
    final beforePhoto = unlocked[beforeIndex];
    final afterPhoto = unlocked[afterIndex];

    Future<void> pickBefore() async {
      final picked = await showDayPickerSheet(
        context,
        title: 'Before day',
        unlocked: unlocked,
        firstCaptureAt: firstCaptureAt,
        minIndex: 0,
        maxIndex: afterIndex,
        currentIndex: beforeIndex,
      );
      if (picked != null) notifier.setCompareBeforeIndex(picked);
    }

    Future<void> pickAfter() async {
      final picked = await showDayPickerSheet(
        context,
        title: 'After day',
        unlocked: unlocked,
        firstCaptureAt: firstCaptureAt,
        minIndex: beforeIndex,
        maxIndex: unlocked.length - 1,
        currentIndex: afterIndex,
      );
      if (picked != null) notifier.setCompareAfterIndex(picked);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 40),
      child: Column(
        children: [
          CompareSlider(
            after: UnlockedPhotoImage(
              key: ValueKey(afterPhoto.id),
              photo: afterPhoto,
            ),
            before: UnlockedPhotoImage(
              key: ValueKey(beforePhoto.id),
              photo: beforePhoto,
            ),
            beforeLabel: dayLabel(beforePhoto, firstCaptureAt),
            afterLabel: dayLabel(afterPhoto, firstCaptureAt),
            sliderPct: state.sliderPct,
            onChanged: notifier.onSliderChange,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _DaySelectButton(
                label: 'Before',
                dayText: dayLabel(beforePhoto, firstCaptureAt),
                onTap: pickBefore,
              ),
              _DaySelectButton(
                label: 'After',
                dayText: dayLabel(afterPhoto, firstCaptureAt),
                onTap: pickAfter,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DaySelectButton extends StatelessWidget {
  final String label;
  final String dayText;
  final VoidCallback onTap;

  const _DaySelectButton({
    required this.label,
    required this.dayText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label: ',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: AppColors.inkFaint,
              ),
            ),
            Text(
              dayText,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, size: 16, color: AppColors.accent),
          ],
        ),
      ),
    );
  }
}
