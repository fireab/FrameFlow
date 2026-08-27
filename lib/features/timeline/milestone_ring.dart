import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// CSS `conic-gradient()` equivalent via a built-in [SweepGradient],
/// rotated -90° so 0% aligns to 12 o'clock like the CSS default origin.
/// Generic progress ring — the caller decides what the fraction and center
/// labels mean (e.g. this month's completion percentage).
class MilestoneRing extends StatelessWidget {
  final double fraction; // 0..1
  final String primaryText;

  const MilestoneRing({
    super.key,
    required this.fraction,
    required this.primaryText,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = fraction.clamp(0.0, 1.0);
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -pi / 2,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  colors: [AppColors.accent, AppColors.hairline],
                  stops: [clamped, clamped],
                ),
              ),
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  primaryText,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
