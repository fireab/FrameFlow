import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'weight_tracker_screen.dart';

/// Timeline entry point into the weight tracker — styled like
/// [WorkoutCheckinButton] so the two icon buttons read as a matched pair.
class WeightTrackerEntryButton extends StatelessWidget {
  const WeightTrackerEntryButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Weight',
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const WeightTrackerScreen()),
          );
        },
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.panel,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.monitor_weight_outlined,
            size: 19,
            color: AppColors.accent,
          ),
        ),
      ),
    );
  }
}
