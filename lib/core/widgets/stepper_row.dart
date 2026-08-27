import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The "− N +" row used for both the fixed-duration day count and the
/// milestone workout-count threshold.
class StepperRow extends StatelessWidget {
  final String Function(int value) labelBuilder;
  final int value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const StepperRow({
    super.key,
    required this.labelBuilder,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppColors.ink,
                ),
                children: [TextSpan(text: labelBuilder(value))],
              ),
            ),
          ),
          Row(
            children: [
              _StepButton(icon: Icons.remove, onTap: onDecrement),
              const SizedBox(width: AppSpacing.md),
              _StepButton(icon: Icons.add, onTap: onIncrement),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _StepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Icon(icon, size: 16, color: AppColors.ink),
      ),
    );
  }
}
