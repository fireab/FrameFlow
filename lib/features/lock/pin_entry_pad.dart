import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

const int kPinLength = 4;

/// Dot progress indicator + numeric keypad, shared by the lock screen and
/// every PIN setup/change flow. Purely presentational — the caller owns
/// [value] and reacts to [onChanged]; this widget doesn't auto-submit on
/// its own so callers can decide exactly when a full PIN is "complete"
/// (e.g. after a brief delay, so the last digit's dot is visible before
/// moving on).
class PinEntryPad extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  const PinEntryPad({
    super.key,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  void _onDigit(String digit) {
    if (value.length >= kPinLength) return;
    onChanged(value + digit);
  }

  void _onBackspace() {
    if (value.isEmpty) return;
    onChanged(value.substring(0, value.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(kPinLength, (i) {
            final filled = i < value.length;
            return Container(
              width: 14,
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.accent : Colors.transparent,
                border: Border.all(color: AppColors.accent, width: 1.5),
              ),
            );
          }),
        ),
        // Fixed-height reservation deliberately avoided here — a boxed
        // height just clips the text underneath it instead of actually
        // reserving room for it. Accepting a small layout shift when an
        // error appears reads far better than a silently truncated
        // message.
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              errorText!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: AppColors.danger),
            ),
          ),
        const SizedBox(height: AppSpacing.xxl),
        _Keypad(onDigit: _onDigit, onBackspace: _onBackspace),
      ],
    );
  }
}

class _Keypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  const _Keypad({required this.onDigit, required this.onBackspace});

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final digit in row)
                  _KeypadButton(label: digit, onTap: () => onDigit(digit)),
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 72, height: 72),
            _KeypadButton(label: '0', onTap: () => onDigit('0')),
            SizedBox(
              width: 72,
              height: 72,
              child: IconButton(
                onPressed: onBackspace,
                icon: const Icon(
                  Icons.backspace_outlined,
                  size: 20,
                  color: AppColors.inkFaint,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeypadButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 60,
          height: 60,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.panel,
            shape: BoxShape.circle,
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Sora',
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
