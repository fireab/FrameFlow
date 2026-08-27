import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../state/providers.dart';
import 'pin_setup_form.dart';

/// Pushed from Settings for both "turn on App Lock" and "change PIN" —
/// onboarding's own PIN step uses the same [PinSetupForm] but wires
/// completion to the onboarding flow instead of a plain pop.
class PinSetupScreen extends ConsumerWidget {
  const PinSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.ink),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: PinSetupForm(
            onComplete: (pin) async {
              await ref.read(appNotifierProvider.notifier).setAppLockPin(pin);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ),
      ),
    );
  }
}
