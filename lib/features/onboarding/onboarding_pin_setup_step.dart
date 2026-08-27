import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../state/providers.dart';
import '../lock/pin_setup_form.dart';
import 'onboarding_step_header.dart';

/// Last onboarding step — locking the app itself with a PIN, separate
/// from (and never tied to) the Recovery Code set two steps ago. Optional:
/// "Skip for now" finishes onboarding with App Lock left off, changeable
/// any time from Settings.
class OnboardingPinSetupStep extends ConsumerWidget {
  const OnboardingPinSetupStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingStepHeader(
          title: 'Lock the app',
          onBack: notifier.goPinSetupBackToRhythm,
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: Text(
            'Add a PIN so FrameFlow stays private even if someone else has your phone unlocked. This is separate from your Recovery Code — forgetting it never risks your photos.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: AppColors.inkFaint,
              height: 1.55,
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: PinSetupForm(onComplete: notifier.finishOnboardingWithPin),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Center(
            child: GestureDetector(
              onTap: notifier.skipPinSetupAndFinishOnboarding,
              child: const Text(
                'Skip for now',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkFaint,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}
