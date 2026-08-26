import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/providers.dart';

class OnboardingWelcomeStep extends ConsumerWidget {
  const OnboardingWelcomeStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                margin: const EdgeInsets.only(bottom: AppSpacing.xxxl),
                decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppSpacing.radiusXl)),
              ),
              const Text('FrameFlow', style: AppTextStyles.onboardingTitle),
              const SizedBox(height: AppSpacing.lg),
              const Text(
                "A private, time-locked record of your progress. Photos stay encrypted and locked away until you're ready to see how far you've come.",
                style: AppTextStyles.body,
              ),
            ],
          ),
          Column(
            children: [
              const _Bullet(text: 'Encrypted on your phone before it ever leaves'),
              const SizedBox(height: AppSpacing.screenGap),
              const _Bullet(text: 'Stored in your own private Telegram channel'),
              const SizedBox(height: AppSpacing.screenGap),
              const _Bullet(text: 'Unlocks on your schedule, not on demand'),
              const SizedBox(height: AppSpacing.xxl),
              PrimaryButton(label: 'Get started', onPressed: notifier.goWelcomeToConnect),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 7, right: 12),
          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, color: AppColors.bulletTextMuted, height: 1.5),
          ),
        ),
      ],
    );
  }
}
