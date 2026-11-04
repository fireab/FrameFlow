import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../../services/storage/entities/photo_entity.dart';
import '../../services/storage/entities/workout_log_entity.dart';
import '../../state/providers.dart';
import 'activity_calendar_data.dart';

const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const List<String> _weekdayHeaderLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

class ActivityCalendarScreen extends ConsumerStatefulWidget {
  const ActivityCalendarScreen({super.key});

  @override
  ConsumerState<ActivityCalendarScreen> createState() =>
      _ActivityCalendarScreenState();
}

class _ActivityCalendarScreenState
    extends ConsumerState<ActivityCalendarScreen> {
  late DateTime _displayedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );
  bool _forward = true;

  void _goPrevMonth() {
    setState(() {
      _forward = false;
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month - 1,
      );
    });
  }

  void _goNextMonth() {
    setState(() {
      _forward = true;
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + 1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Like the Timeline's progress ring, the calendar describes the
    // displayed Flow: its schedule, its range, its own activity.
    final flowsLoaded = ref.watch(flowsProvider).hasValue;
    final flow = ref.watch(displayedFlowProvider);
    final photos = (ref.watch(photosProvider).valueOrNull ?? const [])
        .where((p) => p.flowId == flow?.id)
        .toList();
    final workoutLogs = (ref.watch(workoutLogsProvider).valueOrNull ?? const [])
        .where((w) => w.flowId == flow?.id)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.ink),
        title: const Text('Activity', style: AppTextStyles.stepTitle),
      ),
      body: !flowsLoaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _MonthHeader(
                  month: _displayedMonth,
                  onPrev: _goPrevMonth,
                  onNext: _goNextMonth,
                ),
                Expanded(
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final offset = Tween<Offset>(
                          begin: Offset(_forward ? 0.18 : -0.18, 0),
                          end: Offset.zero,
                        ).animate(animation);
                        return SlideTransition(
                          position: offset,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: SingleChildScrollView(
                        key: ValueKey(_displayedMonth),
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                        child: Column(
                          children: [
                            _MonthStatsRow(
                              month: _displayedMonth,
                              photos: photos,
                              workoutLogs: workoutLogs,
                            ),
                            const SizedBox(height: AppSpacing.screenH),
                            _CalendarGrid(
                              month: _displayedMonth,
                              photos: photos,
                              workoutLogs: workoutLogs,
                              flow: flow,
                            ),
                            const SizedBox(height: AppSpacing.screenH),
                            const _Legend(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _MonthHeader({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _NavButton(icon: Icons.chevron_left, onTap: onPrev),
          Text(
            '${_monthNames[month.month - 1]} ${month.year}',
            style: AppTextStyles.stepTitle,
          ),
          _NavButton(icon: Icons.chevron_right, onTap: onNext),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _NavButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: const BoxDecoration(
          color: AppColors.panel,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: AppColors.ink),
      ),
    );
  }
}

class _MonthStatsRow extends StatelessWidget {
  final DateTime month;
  final List<PhotoEntity> photos;
  final List<WorkoutLogEntity> workoutLogs;

  const _MonthStatsRow({
    required this.month,
    required this.photos,
    required this.workoutLogs,
  });

  @override
  Widget build(BuildContext context) {
    final workoutsThisMonth = workoutLogs
        .where(
          (w) =>
              w.loggedAt.year == month.year && w.loggedAt.month == month.month,
        )
        .length;
    final photosThisMonth = photos
        .where(
          (p) =>
              p.capturedAt.year == month.year &&
              p.capturedAt.month == month.month,
        )
        .length;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.06),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatColumn(
              value: '$workoutsThisMonth',
              label: 'workouts',
              color: AppColors.accent,
            ),
          ),
          Container(width: 1, height: 32, color: AppColors.hairline),
          Expanded(
            child: _StatColumn(
              value: '$photosThisMonth',
              label: 'photos',
              color: AppColors.info,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatColumn({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            color: AppColors.inkFaint,
          ),
        ),
      ],
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  final DateTime month;
  final List<PhotoEntity> photos;
  final List<WorkoutLogEntity> workoutLogs;

  /// Null only before the user has any Flow — then nothing is scheduled.
  final FlowEntity? flow;

  const _CalendarGrid({
    required this.month,
    required this.photos,
    required this.workoutLogs,
    required this.flow,
  });

  @override
  Widget build(BuildContext context) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Dart's DateTime.weekday is 1=Monday..7=Sunday; our grid starts on
    // Sunday, so Sunday needs 0 leading blanks, everything else is its
    // own weekday number.
    final leadingBlanks = firstOfMonth.weekday == DateTime.sunday
        ? 0
        : firstOfMonth.weekday;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final workoutDays = workoutLogs
        .map((w) => DateTime(w.loggedAt.year, w.loggedAt.month, w.loggedAt.day))
        .toSet();
    final photoDays = photos
        .map(
          (p) =>
              DateTime(p.capturedAt.year, p.capturedAt.month, p.capturedAt.day),
        )
        .toSet();
    final unlockDays = photos
        .where((p) => p.unlockDate != null)
        .map(
          (p) => DateTime(
            p.unlockDate!.year,
            p.unlockDate!.month,
            p.unlockDate!.day,
          ),
        )
        .toSet();

    final trackingStartedAt = flow?.startDate ?? today;

    return Column(
      children: [
        Row(
          children: [
            for (final label in _weekdayHeaderLabels)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkFainter,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
          ),
          itemCount: leadingBlanks + daysInMonth,
          itemBuilder: (context, index) {
            if (index < leadingBlanks) return const SizedBox.shrink();
            final dayNumber = index - leadingBlanks + 1;
            final day = DateTime(month.year, month.month, dayNumber);
            final weekdayIndex = day.weekday % 7; // 0=Sunday..6=Saturday

            final activity = computeDayActivity(
              day: day,
              today: today,
              trackingStartedAt: trackingStartedAt,
              trackingEndsAt: flow?.endDate,
              gymScheduled: flow?.gymWeekdays[weekdayIndex] ?? false,
              photoScheduled: flow?.photoWeekdays[weekdayIndex] ?? false,
              hasWorkout: workoutDays.contains(day),
              hasPhoto: photoDays.contains(day),
            );

            return _DayCell(
              dayNumber: dayNumber,
              activity: activity,
              isToday: day == today,
              isUnlockDay: unlockDays.contains(day),
            );
          },
        ),
      ],
    );
  }
}

const Color _unlockAmber = Color(0xFFD97706);

class _DayCell extends StatelessWidget {
  final int dayNumber;
  final DayActivity activity;
  final bool isToday;
  final bool isUnlockDay;

  const _DayCell({
    required this.dayNumber,
    required this.activity,
    required this.isToday,
    required this.isUnlockDay,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isUnlockDay ? _unlockAmber.withValues(alpha: 0.14) : null,
        border: isToday
            ? Border.all(color: AppColors.accent, width: 1.5)
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$dayNumber',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ActivityDot(level: activity.gym, color: AppColors.accent),
              const SizedBox(width: 3),
              _ActivityDot(level: activity.photo, color: AppColors.info),
            ],
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 9,
            child: isUnlockDay
                ? const Icon(
                    Icons.lock_open_rounded,
                    size: 9,
                    color: _unlockAmber,
                  )
                : null,
          ),
          const SizedBox(height: 2),
        ],
      ),
    );
  }
}

class _ActivityDot extends StatelessWidget {
  final DayActivityLevel level;
  final Color color;

  const _ActivityDot({required this.level, required this.color});

  @override
  Widget build(BuildContext context) {
    const size = 6.0;
    switch (level) {
      case DayActivityLevel.none:
        return const SizedBox(width: size, height: size);
      case DayActivityLevel.done:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        );
      case DayActivityLevel.expected:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1),
          ),
        );
      case DayActivityLevel.missed:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.25),
          ),
        );
    }
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _LegendRow(
                  level: DayActivityLevel.done,
                  color: AppColors.accent,
                  label: 'Worked out',
                ),
              ),
              Expanded(
                child: _LegendRow(
                  level: DayActivityLevel.done,
                  color: AppColors.info,
                  label: 'Photo taken',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _LegendRow(
                  level: DayActivityLevel.expected,
                  color: AppColors.accent,
                  label: 'Gym expected',
                ),
              ),
              Expanded(
                child: _LegendRow(
                  level: DayActivityLevel.expected,
                  color: AppColors.info,
                  label: 'Photo expected',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _LegendRow(
                  level: DayActivityLevel.missed,
                  color: AppColors.accent,
                  label: 'Missed',
                ),
              ),
              const Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_open_rounded,
                      size: 12,
                      color: _unlockAmber,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Photo unlocked',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final DayActivityLevel level;
  final Color color;
  final String label;

  const _LegendRow({
    required this.level,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActivityDot(level: level, color: color),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}
