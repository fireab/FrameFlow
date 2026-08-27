import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/loading_spinner.dart';

class CaptureBusyOverlay extends StatelessWidget {
  const CaptureBusyOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.ink.withValues(alpha: 0.82),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LoadingSpinner(size: 26, color: Colors.white),
            SizedBox(height: 14),
            Text(
              'Encrypting and queueing for backup…',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
