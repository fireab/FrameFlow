import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/loading_spinner.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/providers.dart';
import 'pin_entry_pad.dart';
import 'pin_setup_form.dart';

enum _LockScreenMode { pin, forgotPinCode, forgotPinNewPin }

/// Shown for `AppScreen.locked` — on cold launch when a PIN is set, and
/// after the app has been backgrounded past the configured grace period.
/// Blocks everything else from rendering underneath it.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  _LockScreenMode _mode = _LockScreenMode.pin;
  String _pinInput = '';
  String? _pinError;
  bool _verifyingPin = false;

  final TextEditingController _codeController = TextEditingController();
  String? _codeError;
  bool _verifyingCode = false;
  String _verifiedRecoveryCode = '';

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _onPinChanged(String value) async {
    setState(() {
      _pinInput = value;
      _pinError = null;
    });
    if (value.length != kPinLength) return;

    setState(() => _verifyingPin = true);
    final ok = await ref.read(appNotifierProvider.notifier).unlockApp(value);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _verifyingPin = false;
        _pinInput = '';
        _pinError = 'Wrong PIN — try again';
      });
    }
    // On success the root screen switch moves on by itself (state.screen
    // flips to main) — nothing left to reset here.
  }

  Future<void> _onSubmitRecoveryCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _verifyingCode = true;
      _codeError = null;
    });
    final ok = await ref
        .read(appNotifierProvider.notifier)
        .verifyRecoveryCodeForPinReset(code);
    if (!mounted) return;
    setState(() {
      _verifyingCode = false;
      if (ok) {
        _verifiedRecoveryCode = code;
        _mode = _LockScreenMode.forgotPinNewPin;
      } else {
        _codeError = "That code didn't work — check it and try again.";
      }
    });
  }

  Future<void> _onNewPinConfirmed(String newPin) async {
    await ref
        .read(appNotifierProvider.notifier)
        .resetPinWithRecoveryCode(_verifiedRecoveryCode, newPin);
    // Success flips state.screen to main by itself; a failure here would
    // mean the code stopped verifying between the two steps, which isn't
    // a realistic race for a value already confirmed moments ago.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Center(
            child: SingleChildScrollView(
              child: switch (_mode) {
                _LockScreenMode.pin => _buildPinEntry(),
                _LockScreenMode.forgotPinCode => _buildForgotPinCode(),
                _LockScreenMode.forgotPinNewPin => _buildForgotPinNewPin(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPinEntry() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 52,
          height: 52,
          margin: const EdgeInsets.only(bottom: AppSpacing.xxl),
          decoration: const BoxDecoration(
            color: AppColors.accent,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.lock_outline, color: Colors.white),
        ),
        const Text(
          'Enter your PIN',
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        if (_verifyingPin)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: LoadingSpinner(),
          )
        else
          PinEntryPad(
            value: _pinInput,
            onChanged: _onPinChanged,
            errorText: _pinError,
          ),
        const SizedBox(height: AppSpacing.xxl),
        GestureDetector(
          onTap: () => setState(() => _mode = _LockScreenMode.forgotPinCode),
          child: const Text(
            'Forgot PIN?',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.accent,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForgotPinCode() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Reset with your Recovery Code',
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text(
          "Enter the Recovery Code you saved during setup. This proves it's you, without needing a network connection or starting over.",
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
        if (_codeError != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            _codeError!,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              color: AppColors.danger,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (_verifyingCode)
          const Center(child: LoadingSpinner())
        else
          PrimaryButton(label: 'Continue', onPressed: _onSubmitRecoveryCode),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: GestureDetector(
            onTap: () => setState(() {
              _mode = _LockScreenMode.pin;
              _codeError = null;
            }),
            child: const Text(
              'Back to PIN',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.inkFaint,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForgotPinNewPin() {
    return PinSetupForm(onComplete: _onNewPinConfirmed);
  }
}
