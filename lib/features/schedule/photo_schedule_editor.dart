import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/schedule_summary.dart';
import '../../core/widgets/chip_selector.dart';
import '../../core/widgets/stepper_row.dart';
import '../../core/widgets/time_picker_row.dart';
import '../../state/app_notifier.dart';
import '../../state/providers.dart';

class PhotoScheduleEditor extends ConsumerWidget {
  const PhotoScheduleEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PROGRESS PHOTO DAYS (UP TO ${AppNotifier.maxPhotoWeekdays})',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: AppSpacing.lg),
        ChipRow(
          labels: weekdayLabels,
          isSelected: (i) => state.photoWeekdays[i],
          onSelect: (i) {
            final ok = notifier.togglePhotoWeekday(i);
            if (!ok) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'You can pick up to ${AppNotifier.maxPhotoWeekdays} photo days.',
                  ),
                ),
              );
            }
          },
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('PHOTO TIME', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        TimePickerRow(
          minutesOfDay: state.photoTimeMinutesOfDay,
          onChanged: notifier.setPhotoTimeMinutesOfDay,
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('PHOTOS ALLOWED PER DAY', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        StepperRow(
          labelBuilder: (v) => 'Up to $v photo${v == 1 ? '' : 's'} per day',
          value: state.maxPhotosPerDay,
          onDecrement: notifier.decMaxPhotosPerDay,
          onIncrement: notifier.incMaxPhotosPerDay,
        ),
      ],
    );
  }
}
