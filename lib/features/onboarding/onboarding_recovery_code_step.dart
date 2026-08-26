import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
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

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const OnboardingStepHeader(title: 'Save your recovery code'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "This code is the only way to unlock your backup if you ever reinstall FrameFlow or switch phones. FrameFlow never sees it again after this screen — there's no "
                  '"forgot password" option, so losing it means losing access to everything backed up in your Telegram chat.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: AppColors.inkFaint,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.panel,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  ),
                  child: SelectableText(
                    code,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                      color: AppColors.ink,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                GestureDetector(
                  onTap: () => Clipboard.setData(ClipboardData(text: code)),
                  child: const Text(
                    'Copy to clipboard',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'WHERE TO STORE IT',
                        style: AppTextStyles.label,
                      ),
                      const SizedBox(height: 10),
                      const _RecoveryTip(
                        text: 'Best: a password manager (Bitwarden, 1Password, Apple/Google Passwords) — save it as a note or password entry.',
                      ),
                      const _RecoveryTip(
                        text: 'Also good: written on paper and kept somewhere safe, like you would a Wi-Fi password.',
                      ),
                      const _RecoveryTip(
                        text: "Avoid a plain screenshot or note left on this same phone — if it's lost or wiped, the code goes with it.",
                      ),
                      const SizedBox(height: 12),
                      const Divider(height: 1, color: AppColors.hairline),
                      const SizedBox(height: 12),
                      const Text(
                        'HOW IT GETS USED',
                        style: AppTextStyles.label,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        "You'll only be asked for it once — if you ever reinstall FrameFlow or set it up on a new phone. After reconnecting the same Telegram bot, FrameFlow finds your pinned backup and asks for this code to decrypt it. Enter it exactly as shown here (case-sensitive); a wrong code simply fails to decrypt, so there's no risk of it silently restoring the wrong data.",
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: AppColors.inkFaint,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                GestureDetector(
                  onTap: notifier.acknowledgeRecoveryCode,
                  child: Row(
                    children: [
                      Icon(
                        state.recoveryCodeAcknowledged
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 20,
                        color: state.recoveryCodeAcknowledged
                            ? AppColors.accent
                            : AppColors.inkFaint,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      const Expanded(
                        child: Text(
                          "I've saved this somewhere safe",
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: PrimaryButton(
              label: 'Continue',
              onPressed: state.recoveryCodeAcknowledged
                  ? notifier.continueFromRecoveryCode
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecoveryTip extends StatelessWidget {
  final String text;
  const _RecoveryTip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(top: 6, right: 10),
            decoration: const BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: AppColors.inkFaint,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
