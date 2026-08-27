import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import 'pin_entry_pad.dart';

/// Enter a [kPinLength]-digit PIN, then confirm it matches — shared by
/// onboarding's PIN setup step, the Settings "turn on / change PIN" flow,
/// and the "forgot PIN" recovery flow's "set a new one" step. All state
/// here is local and transient; the caller only ever hears about a
/// successfully confirmed PIN via [onComplete].
class PinSetupForm extends StatefulWidget {
  final ValueChanged<String> onComplete;

  const PinSetupForm({super.key, required this.onComplete});

  @override
  State<PinSetupForm> createState() => _PinSetupFormState();
}

class _PinSetupFormState extends State<PinSetupForm> {
  String? _firstEntry;
  String _currentInput = '';
  String? _error;

  void _onChanged(String value) {
    setState(() {
      _currentInput = value;
      _error = null;
    });
    if (value.length != kPinLength) return;

    // A brief delay so the final dot fills in before the pad clears —
    // submitting the instant the 4th digit lands feels like the tap
    // didn't register.
    Future.delayed(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      if (_firstEntry == null) {
        setState(() {
          _firstEntry = value;
          _currentInput = '';
        });
        return;
      }
      if (value == _firstEntry) {
        widget.onComplete(value);
        return;
      }
      setState(() {
        _firstEntry = null;
        _currentInput = '';
        _error = "PINs didn't match — try again";
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final confirming = _firstEntry != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          confirming ? 'Confirm your PIN' : 'Choose a 4-digit PIN',
          style: const TextStyle(
            fontFamily: 'Sora',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        PinEntryPad(
          value: _currentInput,
          onChanged: _onChanged,
          errorText: _error,
        ),
      ],
    );
  }
}
