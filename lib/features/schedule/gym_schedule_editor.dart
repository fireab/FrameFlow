import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/schedule_summary.dart';
import '../../core/widgets/chip_selector.dart';
import '../../core/widgets/time_picker_row.dart';
import '../../state/providers.dart';

/// Shared between onboarding's Rhythm step and the Settings accordion —
/// multi-select gym days + a real time picker (any time, not just a
/// fixed preset).
class GymScheduleEditor extends ConsumerWidget {
  const GymScheduleEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('GYM DAYS', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        ChipRow(
          labels: weekdayLabels,
          isSelected: (i) => state.gymWeekdays[i],
          onSelect: notifier.toggleGymDay,
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('GYM TIME', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        TimePickerRow(
          minutesOfDay: state.gymTimeMinutesOfDay,
          onChanged: notifier.setGymTimeMinutesOfDay,
        ),
      ],
    );
  }
}
