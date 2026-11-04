import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/workout_checkin_status.dart';
import '../../state/providers.dart';

/// The resolved scope decision for FR-2.3's undefined "workout logged"
/// event: a manual check-in affordance on the Timeline, the sole source
/// feeding the milestone lock rule. Icon-only by request — the [Tooltip]
/// keeps a label available on long-press without cluttering the row.
///
/// One check-in per calendar day (enforced in `WorkoutLogRepository`) —
/// three states, computed fresh on every rebuild from `workoutLogsProvider`
/// rather than a live-ticking timer, same as the rest of the Timeline's
/// "as of right now" text:
///
/// - not logged today → tap logs it
/// - logged, still inside the undo window → tap undoes it
/// - logged, window passed → locked in, tap does nothing
class WorkoutCheckinButton extends ConsumerWidget {
  const WorkoutCheckinButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    final workoutLogs = ref.watch(workoutLogsProvider).valueOrNull ?? const [];
    final now = DateTime.now();
    final todaysLog = workoutLogs
        .where(
          (w) =>
              w.loggedAt.year == now.year &&
              w.loggedAt.month == now.month &&
              w.loggedAt.day == now.day,
        )
        .firstOrNull;
    final status = computeWorkoutCheckinStatus(
      todaysLoggedAt: todaysLog?.loggedAt,
      now: now,
    );

    switch (status) {
      case WorkoutCheckinStatus.notLoggedToday:
        return _CircleIconButton(
          tooltip: 'I worked out',
          icon: Icons.fitness_center,
          iconColor: AppColors.accent,
          background: AppColors.panel,
          onTap: () async {
            final logged = await notifier.logWorkout();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  logged
                      ? 'Workout logged'
                      : "You don't have an active Flow right now.",
                ),
                duration: Duration(seconds: logged ? 1 : 2),
              ),
            );
          },
        );
      case WorkoutCheckinStatus.loggedUndoable:
        return _CircleIconButton(
          tooltip: 'Logged — tap to undo',
          icon: Icons.check,
          iconColor: Colors.white,
          background: AppColors.accent,
          onTap: () async {
            final undone = await notifier.undoWorkout();
            if (!context.mounted) return;
            if (undone) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Workout check-in undone'),
                  duration: Duration(seconds: 1),
                ),
              );
            }
          },
        );
      case WorkoutCheckinStatus.loggedLocked:
        return _CircleIconButton(
          tooltip: 'Already logged today',
          icon: Icons.check,
          iconColor: AppColors.inkFainter,
          background: AppColors.panel,
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Already logged today'),
                duration: Duration(seconds: 1),
              ),
            );
          },
        );
    }
  }
}

class _CircleIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color iconColor;
  final Color background;
  final VoidCallback onTap;

  const _CircleIconButton({
    required this.tooltip,
    required this.icon,
    required this.iconColor,
    required this.background,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, size: 19, color: iconColor),
        ),
      ),
    );
  }
}
