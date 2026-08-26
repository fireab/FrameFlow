import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Sora for headings/stat numbers, Inter for everything else — matching
/// the prototype's `font-family` usage exactly. Both are bundled as
/// variable-weight `.ttf` assets (see pubspec.yaml `fonts:`), so any
/// `FontWeight` works without needing a separate asset per weight.
class AppTextStyles {
  AppTextStyles._();

  static const String sora = 'Sora';
  static const String inter = 'Inter';

  static const TextStyle screenTitle = TextStyle(
    fontFamily: sora,
    fontSize: 21,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const TextStyle onboardingTitle = TextStyle(
    fontFamily: sora,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    height: 1.25,
  );

  static const TextStyle stepTitle = TextStyle(
    fontFamily: sora,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const TextStyle statNumber = TextStyle(
    fontFamily: sora,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: inter,
    fontSize: 15,
    color: AppColors.inkFaint,
    height: 1.55,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: inter,
    fontSize: 13.5,
    color: AppColors.ink,
    height: 1.5,
  );

  static const TextStyle label = TextStyle(
    fontFamily: inter,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.inkFaint,
    letterSpacing: 0.4,
  );

  static const TextStyle button = TextStyle(
    fontFamily: inter,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );

  static const TextStyle chip = TextStyle(
    fontFamily: inter,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: inter,
    fontSize: 12,
    color: AppColors.inkFaint,
  );
}
