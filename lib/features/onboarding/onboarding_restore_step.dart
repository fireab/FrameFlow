import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/loading_spinner.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/app_notifier.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import 'onboarding_step_header.dart';

/// Not in the prototype (which always boots to a fresh key) — this chat
/// already has a pinned backup, so offer to restore it instead of
/// silently overwriting it with a brand-new AES key.
class OnboardingRestoreStep extends ConsumerStatefulWidget {
  const OnboardingRestoreStep({super.key});

  @override
  ConsumerState<OnboardingRestoreStep> createState() =>
      _OnboardingRestoreStepState();
}

class _OnboardingRestoreStepState extends ConsumerState<OnboardingRestoreStep> {
  late final TextEditingController _codeController = TextEditingController(
    text: ref.read(appNotifierProvider).restoreRecoveryCodeInput,
  );

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);

    // Scrolls when the keyboard is up (it takes ~40% of the screen while
    // pasting the code); otherwise fills the screen so the buttons sit at
    // the bottom, as before.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: _buildContent(state, notifier)),
        ),
      ),
    );
  }

  Widget _buildContent(AppState state, AppNotifier notifier) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const OnboardingStepHeader(title: 'Continue an earlier setup?'),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your recovery code is what links you to your data. Enter it to '
                'continue an earlier setup — from this phone if it still has '
                'that data, or from the backup pinned in this chat. Without a '
                'code, start fresh: earlier data stays on this phone, '
                'untouched, for its own code.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppColors.inkFaint,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              TextField(
                controller: _codeController,
                onChanged: notifier.onRestoreRecoveryCodeChange,
                maxLines: 2,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13.5,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: 'Paste your recovery code',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    borderSide: const BorderSide(color: AppColors.hairline),
                  ),
                ),
              ),
              if (state.restoreErrorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  state.restoreErrorMessage!,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            children: [
              if (state.restoreInProgress)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 15),
                  child: LoadingSpinner(),
                )
              else ...[
                PrimaryButton(
                  label: 'Continue with this code',
                  onPressed: state.restoreRecoveryCodeInput.trim().isEmpty
                      ? null
                      : notifier.submitRestore,
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: "I don't have it — start fresh",
                  outlined: true,
                  onPressed: notifier.declineRestoreAndStartFresh,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
