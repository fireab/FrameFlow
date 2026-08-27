import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import 'onboarding_connect_step.dart';
import 'onboarding_pin_setup_step.dart';
import 'onboarding_recovery_code_step.dart';
import 'onboarding_restore_step.dart';
import 'onboarding_rhythm_step.dart';
import 'onboarding_welcome_step.dart';

class OnboardingFlow extends ConsumerWidget {
  const OnboardingFlow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(appNotifierProvider.select((s) => s.onboardingStep));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: switch (step) {
          OnboardingStep.welcome => const OnboardingWelcomeStep(),
          OnboardingStep.connect => const OnboardingConnectStep(),
          OnboardingStep.restorePrompt => const OnboardingRestoreStep(),
          OnboardingStep.recoveryCode => const OnboardingRecoveryCodeStep(),
          OnboardingStep.rhythm => const OnboardingRhythmStep(),
          OnboardingStep.pinSetup => const OnboardingPinSetupStep(),
        },
      ),
    );
  }
}
