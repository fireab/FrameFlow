import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// CSS `conic-gradient()` equivalent via a built-in [SweepGradient],
/// rotated -90° so 0% aligns to 12 o'clock like the CSS default origin.
class MilestoneRing extends StatelessWidget {
  final int workoutsLogged;
  final int goal;

  const MilestoneRing({super.key, required this.workoutsLogged, required this.goal});

  @override
  Widget build(BuildContext context) {
    final fraction = goal <= 0 ? 0.0 : (workoutsLogged / goal).clamp(0.0, 1.0);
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
                  stops: [fraction, fraction],
                ),
              ),
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$workoutsLogged', style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                Text('/$goal', style: const TextStyle(fontFamily: 'Inter', fontSize: 8, color: AppColors.inkFaint)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
