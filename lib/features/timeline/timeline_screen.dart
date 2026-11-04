import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/segmented_control.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import '../flows/flow_header_card.dart';
import '../weight/weight_tracker_entry_button.dart';
import 'activity_calendar_data.dart';
import 'activity_calendar_screen.dart';
import 'compare_view.dart';
import 'gallery_view.dart';
import 'milestone_ring.dart';
import 'slideshow_view.dart';
import 'timeline_view_model.dart';
import 'week_activity_bars.dart';
import 'workout_checkin_button.dart';

void _openActivityCalendar(BuildContext context) {
  Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) =>
          const ActivityCalendarScreen(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
              child: child,
            ),
          ),
        );
      },
    ),
  );
}

class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photosAsync = ref.watch(photosProvider);
    final flow = ref.watch(displayedFlowProvider);
    final workoutLogsAsync = ref.watch(workoutLogsProvider);
    final view = ref.watch(appNotifierProvider.select((s) => s.timelineView));
    final notifier = ref.read(appNotifierProvider.notifier);

    // The Timeline shows one Flow — the current one, else the latest.
    // Past Flows' photos live under Flow details → its photos.
    final photos = (photosAsync.valueOrNull ?? const [])
        .where((p) => p.flowId == flow?.id)
        .toList();
    final workoutLogs = (workoutLogsAsync.valueOrNull ?? const [])
        .where((w) => w.flowId == flow?.id)
        .toList();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // The ring describes the displayed Flow only — its schedule, its range,
    // its own check-ins and photos.
    final workoutDays = workoutLogs
        .map((w) => DateTime(w.loggedAt.year, w.loggedAt.month, w.loggedAt.day))
        .toSet();
    final photoDays = photos
        .map(
          (p) =>
              DateTime(p.capturedAt.year, p.capturedAt.month, p.capturedAt.day),
        )
        .toSet();
    final monthlyProgress = flow == null
        ? const MonthlyProgress(earnedPoints: 0, totalScheduledDays: 0)
        : computeMonthlyProgress(
            today: today,
            trackingStartedAt: flow.startDate,
            trackingEndsAt: flow.endDate,
            gymWeekdays: flow.gymWeekdays,
            photoWeekdays: flow.photoWeekdays,
            workoutDays: workoutDays,
            photoDays: photoDays,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Timeline', style: AppTextStyles.screenTitle),
              const SizedBox(height: 3),
              Text(
                photoCountText(photos),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  color: AppColors.inkFaint,
                ),
              ),
              const SizedBox(height: AppSpacing.base),
              const FlowHeaderCard(),
              const SizedBox(height: AppSpacing.base),
              const Row(
                children: [
                  WorkoutCheckinButton(),
                  SizedBox(width: 10),
                  WeightTrackerEntryButton(),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
              onTap: () => _openActivityCalendar(context),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.ink.withValues(alpha: 0.08),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        MilestoneRing(
                          fraction: monthlyProgress.fraction,
                          primaryText: '${monthlyProgress.percent}%',
                        ),
                        const SizedBox(width: AppSpacing.screenGap),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _Stat(
                                value: '${computeStreak(workoutLogs)}',
                                label: 'day streak',
                              ),
                              _Stat(value: '${photos.length}', label: 'photos'),
                              _Stat(
                                value: nextUnlockText(photos),
                                label: 'next unlock',
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: AppColors.inkFainter,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.screenGap),
                    WeekActivityBars(
                      activity: computeWeekActivity(workoutLogs),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 2, 22, 0),
          child: AppSegmentedControl(
            labels: const ['Gallery', 'Compare', 'Slideshow'],
            selectedIndex: TimelineView.values.indexOf(view),
            onSelect: (i) => notifier.setTimelineView(TimelineView.values[i]),
          ),
        ),
        const Divider(height: 1, color: AppColors.hairline),
        Expanded(
          child: switch (view) {
            TimelineView.gallery => GalleryView(photos: photos),
            TimelineView.compare => SingleChildScrollView(
              child: CompareView(photos: photos),
            ),
            TimelineView.slideshow => SingleChildScrollView(
              child: SlideshowView(photos: photos),
            ),
          },
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppTextStyles.statNumber),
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
