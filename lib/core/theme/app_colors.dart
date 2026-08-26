import 'package:flutter/material.dart';

/// Color tokens lifted directly from the prototype's inline styles. The two
/// `oklch()` values are converted to their exact sRGB hex equivalents (via
/// the standard OKLab -> linear-sRGB matrices) rather than eyeballed.
class AppColors {
  AppColors._();

  /// oklch(0.9 0.015 60) — warm off-white screen background, not a
  /// neutral gray.
  static const Color background = Color(0xFFE6DCD4);

  static const Color surface = Color(0xFFFFFFFF);
  static const Color accent = Color(0xFF4338CA);
  static const Color ink = Color(0xFF0F172A);
  static const Color inkFaint = Color(0xFF64748B);
  static const Color inkFainter = Color(0xFF94A3B8);
  static const Color hairline = Color(0xFFE2E8F0);
  static const Color panel = Color(0xFFF1F5F9);
  static const Color info = Color(0xFF0EA5E9);
  static const Color infoBg = Color(0xFFE0F2FE);
  static const Color infoText = Color(0xFF0369A1);
  static const Color danger = Color(0xFFDC2626);

  /// oklch(0.4 0.02 50) — onboarding welcome-screen bullet text only.
  static const Color bulletTextMuted = Color(0xFF51453E);
}
