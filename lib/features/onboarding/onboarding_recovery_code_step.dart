import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/providers.dart';
import 'onboarding_step_header.dart';

/// Not in the prototype — closes the FR-7 backup/recovery gap identified
/// during planning: the AES key generated on this device is shown once,
/// here, as a base64 "Recovery Code" the user must save externally, since
/// it's the only thing that can ever decrypt a restored backup after a
/// reinstall.
class OnboardingRecoveryCodeStep extends ConsumerWidget {
  const OnboardingRecoveryCodeStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    final code = state.recoveryCode ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const OnboardingStepHeader(title: 'Save your recovery code'),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This code is the only way to unlock your backup if you ever reinstall FrameFlow or switch phones. Save it somewhere safe — a password manager or written down. FrameFlow never sees it again after this screen.',
                style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, color: AppColors.inkFaint, height: 1.55),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.panel, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                child: SelectableText(
                  code,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: AppColors.ink, height: 1.5),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              GestureDetector(
                onTap: () => Clipboard.setData(ClipboardData(text: code)),
                child: const Text('Copy to clipboard', style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.accent)),
              ),
              const SizedBox(height: AppSpacing.xl),
              GestureDetector(
                onTap: notifier.acknowledgeRecoveryCode,
                child: Row(
                  children: [
                    Icon(
                      state.recoveryCodeAcknowledged ? Icons.check_box : Icons.check_box_outline_blank,
                      size: 20,
                      color: state.recoveryCodeAcknowledged ? AppColors.accent : AppColors.inkFaint,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Expanded(
                      child: Text("I've saved this somewhere safe", style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, color: AppColors.ink)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: PrimaryButton(
            label: 'Continue',
            onPressed: state.recoveryCodeAcknowledged ? notifier.continueFromRecoveryCode : null,
          ),
        ),
      ],
    );
  }
}
