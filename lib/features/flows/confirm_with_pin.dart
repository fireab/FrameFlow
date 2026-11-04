import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../state/providers.dart';
import '../lock/pin_entry_pad.dart';
import '../lock/pin_setup_screen.dart';

/// Shows a warning, then [requirePin]. Returns true only if the user
/// confirmed the warning and entered the right PIN.
Future<bool> confirmWithWarningAndPin(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String warning,
  required String confirmLabel,
}) async {
  final proceed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(warning),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  if (proceed != true || !context.mounted) return false;
  return requirePin(context, ref, purpose: confirmLabel);
}

/// Asks for the app-lock PIN before a sensitive action. With no PIN set
/// yet, the user is asked to set one first (which also turns App Lock on),
/// then confirms with it. Returns true only for the right PIN.
Future<bool> requirePin(
  BuildContext context,
  WidgetRef ref, {
  required String purpose,
}) async {
  final notifier = ref.read(appNotifierProvider.notifier);
  if (!await notifier.hasPinSet()) {
    if (!context.mounted) return false;
    final setUp = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Set a PIN first'),
        content: const Text(
          'Stopping or archiving a Flow is confirmed with your PIN. Set a '
          '4-digit PIN to continue — it also turns on App Lock, which you '
          'can manage in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Set PIN'),
          ),
        ],
      ),
    );
    if (setUp != true || !context.mounted) return false;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PinSetupScreen()));
    if (!context.mounted || !await notifier.hasPinSet()) return false;
  }
  if (!context.mounted) return false;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    // The keypad is taller than a default sheet's 9/16-of-screen cap.
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    builder: (_) => _PinConfirmSheet(purpose: purpose),
  );
  return ok == true;
}

class _PinConfirmSheet extends ConsumerStatefulWidget {
  final String purpose;
  const _PinConfirmSheet({required this.purpose});

  @override
  ConsumerState<_PinConfirmSheet> createState() => _PinConfirmSheetState();
}

class _PinConfirmSheetState extends ConsumerState<_PinConfirmSheet> {
  String _pin = '';
  String? _error;
  bool _checking = false;

  Future<void> _onChanged(String value) async {
    setState(() {
      _pin = value;
      _error = null;
    });
    if (value.length < kPinLength || _checking) return;
    _checking = true;
    final ok = await ref.read(appNotifierProvider.notifier).verifyPin(value);
    _checking = false;
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _pin = '';
        _error = 'Wrong PIN — try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Enter your PIN', style: AppTextStyles.stepTitle),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'to confirm: ${widget.purpose}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.inkFaint,
              ),
            ),
            const SizedBox(height: AppSpacing.screenH),
            PinEntryPad(value: _pin, onChanged: _onChanged, errorText: _error),
          ],
        ),
      ),
    );
  }
}
