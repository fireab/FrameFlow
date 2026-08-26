import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/providers.dart';
import '../schedule/gym_schedule_editor.dart';
import '../schedule/lock_rule_editor.dart';
import '../schedule/photo_schedule_editor.dart';
import 'onboarding_step_header.dart';

class OnboardingRhythmStep extends ConsumerWidget {
  const OnboardingRhythmStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingStepHeader(
          title: 'Set your rhythm',
          onBack: notifier.goRhythmBackToRecoveryCode,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const GymScheduleEditor(),
                const SizedBox(height: AppSpacing.screenH),
                const Divider(height: 1, color: AppColors.hairline),
                const SizedBox(height: AppSpacing.screenH),
                const PhotoScheduleEditor(),
                const SizedBox(height: AppSpacing.screenH),
                const Divider(height: 1, color: AppColors.hairline),
                const SizedBox(height: AppSpacing.screenH),
                const LockRuleEditor(),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: PrimaryButton(
            label: 'Finish setup',
            onPressed: notifier.finishOnboarding,
          ),
        ),
      ],
    );
  }
}
