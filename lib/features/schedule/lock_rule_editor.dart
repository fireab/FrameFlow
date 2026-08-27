import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/schedule_summary.dart';
import '../../core/widgets/chip_selector.dart';
import '../../core/widgets/segmented_control.dart';
import '../../core/widgets/stepper_row.dart';
import '../../services/lock/unlock_rule_engine.dart';
import '../../state/providers.dart';

class LockRuleEditor extends ConsumerWidget {
  const LockRuleEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    final selectedIndex = LockRuleType.values.indexWhere(
      (t) => t.snapshotValue == state.lockRuleType,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('TIME-LOCK RULE', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        AppSegmentedControl(
          labels: lockRuleLabels,
          selectedIndex: selectedIndex,
          onSelect: (i) => notifier.setLockRuleType(LockRuleType.values[i]),
        ),
        const SizedBox(height: AppSpacing.screenGap),
        if (state.lockRuleType == 'fixedDuration')
          StepperRow(
            labelBuilder: (v) => 'Unlock after $v days',
            value: state.lockRuleFixedDurationDays,
            onDecrement: notifier.decLockDays,
            onIncrement: notifier.incLockDays,
          )
        else if (state.lockRuleType == 'fixedDate')
          ChipRow(
            labels: lockDatePresetLabels,
            isSelected: (i) => state.lockRuleFixedDayOfMonthPresetIndex == i,
            onSelect: notifier.setLockDatePresetIndex,
          )
        else
          StepperRow(
            labelBuilder: (v) => 'Unlock after $v workouts',
            value: state.lockRuleMilestoneThreshold,
            onDecrement: notifier.decMilestone,
            onIncrement: notifier.incMilestone,
          ),
      ],
    );
  }
}
