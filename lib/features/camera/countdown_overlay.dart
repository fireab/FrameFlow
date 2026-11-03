import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// The self-timer's on-screen countdown — a large number centered over the
/// live preview. Ignores touches so the preview underneath stays usable.
class CountdownOverlay extends StatelessWidget {
  final int secondsRemaining;

  const CountdownOverlay({super.key, required this.secondsRemaining});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Text(
            '$secondsRemaining',
            key: ValueKey(secondsRemaining),
            style: TextStyle(
              fontFamily: AppTextStyles.sora,
              fontSize: 120,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              shadows: [
                Shadow(
                  color: AppColors.ink.withValues(alpha: 0.6),
                  blurRadius: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
