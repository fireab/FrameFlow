import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../state/providers.dart';

/// The resolved scope decision for FR-2.3's undefined "workout logged"
/// event: a manual check-in affordance on the Timeline, the sole source
/// feeding the milestone lock rule. Icon-only by request — the [Tooltip]
/// keeps the label available on long-press without it cluttering the row.
class WorkoutCheckinButton extends ConsumerWidget {
  const WorkoutCheckinButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);

    return Tooltip(
      message: 'I worked out',
      child: GestureDetector(
        onTap: () {
          notifier.logWorkout();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Workout logged'),
              duration: Duration(seconds: 1),
            ),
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
            Icons.fitness_center,
            size: 19,
            color: AppColors.accent,
          ),
        ),
      ),
    );
  }
}
