import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Transient bottom toast (locked-photo tap feedback). Purely
/// presentational — the 2s auto-dismiss timer lives in `AppNotifier`.
class AppToast extends StatelessWidget {
  final String? text;

  const AppToast({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          ),
          child: Text(
            text!,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
