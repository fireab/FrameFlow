import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Back-arrow + title row used at the top of every onboarding step after
/// the welcome screen.
class OnboardingStepHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;

  const OnboardingStepHeader({super.key, required this.title, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
      child: Row(
        children: [
          if (onBack != null)
            GestureDetector(
              onTap: onBack,
              child: Container(
                width: 28,
                height: 28,
                margin: const EdgeInsets.only(right: 14),
                decoration: const BoxDecoration(
                  color: AppColors.panel,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back,
                  size: 15,
                  color: AppColors.ink,
                ),
              ),
            ),
          // Long titles wrap instead of running off the screen.
          Flexible(child: Text(title, style: AppTextStyles.stepTitle)),
        ],
      ),
    );
  }
}
