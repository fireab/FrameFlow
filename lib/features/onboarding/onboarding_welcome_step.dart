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
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset('assets/branding/logo_mark.png', height: 60),
                const SizedBox(height: AppSpacing.lg2),
                const Text('Frame Flow', style: AppTextStyles.onboardingTitle),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Visual progress tracking for your fitness journey',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg2),
                const Text(
                  "Take a progress photo on your own schedule and FrameFlow locks it away no daily peeking, no doubt-fueled comparisons. When the time you set arrives, it unlocks and shows you the honest before-and-after. Day-to-day change is nearly invisible; a record like this is what makes weeks of consistent work visible.",
                  style: AppTextStyles.body,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxxl),
            Column(
              children: [
                const _Bullet(
                  icon: Icons.lock_outline,
                  text: 'Encrypted on your phone with AES-256 before anything ever leaves it',
                ),
                const SizedBox(height: AppSpacing.screenGap),
                const _Bullet(
                  icon: Icons.telegram,
                  text: 'Stored in a private Telegram chat only you control — no FrameFlow servers, no account, ever',
                ),
                const SizedBox(height: AppSpacing.screenGap),
                const _Bullet(
                  icon: Icons.schedule,
                  text: "Unlocks on the schedule you set, not the moment you're curious",
                ),
                const SizedBox(height: AppSpacing.xxl),
                PrimaryButton(
                  label: 'Get started',
                  onPressed: notifier.goWelcomeToConnect,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Bullet({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(right: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.infoBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
          child: Icon(icon, size: 14, color: AppColors.accent),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                color: AppColors.bulletTextMuted,
                height: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
