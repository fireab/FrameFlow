import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/features/timeline/activity_calendar_data.dart';

void main() {
  // A fixed Monday, so weekday math in the tests below is unambiguous.
  final monday = DateTime(2026, 8, 24);
  final tuesday = DateTime(2026, 8, 25);
  final wednesday = DateTime(2026, 8, 26);

  List<bool> weekdaysOnly(List<int> dartWeekdays) {
    // 0=Sunday..6=Saturday, matching SettingsEntity.gymWeekdays/photoWeekdays.
    final mask = List.filled(7, false);
    for (final d in dartWeekdays) {
      mask[d % 7] = true;
    }
    return mask;
  }

  group('computeMonthlyProgress', () {
    test('a day with only gym scheduled earns the full point when done', () {
      final progress = computeMonthlyProgress(
        today: monday,
        trackingStartedAt: monday,
        gymWeekdays: weekdaysOnly([DateTime.monday]),
        photoWeekdays: weekdaysOnly([]),
        workoutDays: {monday},
        photoDays: {},
      );
      expect(progress.totalScheduledDays, 1);
      expect(progress.earnedPoints, 1.0);
      expect(progress.percent, 100);
    });

    test('a day with only gym scheduled earns nothing when not done', () {
      final progress = computeMonthlyProgress(
        today: monday,
        trackingStartedAt: monday,
        gymWeekdays: weekdaysOnly([DateTime.monday]),
        photoWeekdays: weekdaysOnly([]),
        workoutDays: {},
        photoDays: {},
      );
      expect(progress.totalScheduledDays, 1);
      expect(progress.earnedPoints, 0.0);
    });

    test('both scheduled and both done on the same day still caps at 1 point, not 2', () {
      final progress = computeMonthlyProgress(
        today: monday,
        trackingStartedAt: monday,
        gymWeekdays: weekdaysOnly([DateTime.monday]),
        photoWeekdays: weekdaysOnly([DateTime.monday]),
        workoutDays: {monday},
        photoDays: {monday},
      );
      expect(progress.totalScheduledDays, 1);
      expect(progress.earnedPoints, 1.0);
    });

    test('both scheduled but only one done earns half a point', () {
      final progress = computeMonthlyProgress(
        today: monday,
        trackingStartedAt: monday,
        gymWeekdays: weekdaysOnly([DateTime.monday]),
        photoWeekdays: weekdaysOnly([DateTime.monday]),
        workoutDays: {monday},
        photoDays: {},
      );
      expect(progress.earnedPoints, 0.5);
      expect(progress.fraction, 0.5);
    });

    test('sums across multiple days, unscheduled days are excluded from the total', () {
      final progress = computeMonthlyProgress(
        today: wednesday,
        trackingStartedAt: monday,
        gymWeekdays: weekdaysOnly([DateTime.monday, DateTime.wednesday]),
        photoWeekdays: weekdaysOnly([]),
        workoutDays: {monday}, // Wednesday's gym day is missed
        photoDays: {},
      );
      // Tuesday has nothing scheduled at all, so only Monday + Wednesday count.
      expect(progress.totalScheduledDays, 2);
      expect(progress.earnedPoints, 1.0);
      expect(progress.percent, 50);
    });

    test(
      'days before trackingStartedAt are excluded even if within this month',
      () {
        final progress = computeMonthlyProgress(
          today: wednesday,
          trackingStartedAt: tuesday, // Monday predates tracking
          gymWeekdays: weekdaysOnly([DateTime.monday, DateTime.wednesday]),
          photoWeekdays: weekdaysOnly([]),
          workoutDays: {monday, wednesday},
          photoDays: {},
        );
        // Monday is scheduled and done, but happened before tracking started.
        expect(progress.totalScheduledDays, 1);
        expect(progress.earnedPoints, 1.0);
      },
    );

    test(
      'zero scheduled days yields a zero fraction rather than dividing by zero',
      () {
        final progress = computeMonthlyProgress(
          today: monday,
          trackingStartedAt: monday,
          gymWeekdays: weekdaysOnly([]),
          photoWeekdays: weekdaysOnly([]),
          workoutDays: {},
          photoDays: {},
        );
        expect(progress.totalScheduledDays, 0);
        expect(progress.fraction, 0.0);
      },
    );
  });

  group('resolveTrackingStart', () {
    test('uses the explicit trackingStartedAt when present and activity is on or after it '
        '(the real invariant — a workout log can only exist after onboarding sets this field)', () {
      final resolved = resolveTrackingStart(
        trackingStartedAt: tuesday,
        workoutDays: [wednesday],
        photoDays: [],
        today: wednesday,
      );
      expect(resolved, tuesday);
    });

    test(
      'falls back to the earliest activity when trackingStartedAt is null',
      () {
        final resolved = resolveTrackingStart(
          trackingStartedAt: null,
          workoutDays: [wednesday],
          photoDays: [monday],
          today: wednesday,
        );
        expect(resolved, monday);
      },
    );

    test('falls back to today when there is no signal at all', () {
      final resolved = resolveTrackingStart(
        trackingStartedAt: null,
        workoutDays: [],
        photoDays: [],
        today: wednesday,
      );
      expect(resolved, wednesday);
    });
  });

  group('Flow end date', () {
    test('days after the Flow ended are not counted in the ring', () {
      final progress = computeMonthlyProgress(
        today: DateTime(2026, 11, 20),
        trackingStartedAt: DateTime(2026, 11, 1),
        trackingEndsAt: DateTime(2026, 11, 10),
        gymWeekdays: List.filled(7, true),
        photoWeekdays: List.filled(7, false),
        workoutDays: {},
        photoDays: {},
      );
      expect(progress.totalScheduledDays, 10);
    });

    test('days after the Flow ended show no markers', () {
      final activity = computeDayActivity(
        day: DateTime(2026, 11, 12),
        today: DateTime(2026, 11, 20),
        trackingStartedAt: DateTime(2026, 11, 1),
        trackingEndsAt: DateTime(2026, 11, 10),
        gymScheduled: true,
        photoScheduled: true,
        hasWorkout: false,
        hasPhoto: false,
      );
      expect(activity.gym, DayActivityLevel.none);
      expect(activity.photo, DayActivityLevel.none);
    });
  });
}
