import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../flows/flow_wizard.dart';

/// Onboarding's last setup step: creating the user's first Flow (name,
/// dates, reveal dates, gym/photo rhythm), then on to the optional PIN.
class OnboardingRhythmStep extends ConsumerWidget {
  const OnboardingRhythmStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    return FlowWizard.newFlow(
      finishLabel: 'Continue',
      onExit: notifier.goRhythmBackToRecoveryCode,
      onCreate: (draft) async {
        await notifier.createFlow(draft, replaceCurrent: true);
        notifier.goRhythmToPinSetup();
      },
    );
  }
}
