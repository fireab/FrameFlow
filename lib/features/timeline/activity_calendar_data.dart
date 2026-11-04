/// Per-category status for one calendar day, driving the dot markers in
/// [ActivityCalendarScreen]. Computed separately for gym and photo since
/// they can have entirely different schedules.
enum DayActivityLevel {
  /// Not a scheduled day for this category — no marker shown.
  none,

  /// Scheduled, and already done (a workout log / photo capture exists
  /// for this day).
  done,

  /// Scheduled, today or in the future, not yet done.
  expected,

  /// Scheduled, in the past, and never done.
  missed,
}

class DayActivity {
  final DayActivityLevel gym;
  final DayActivityLevel photo;
  const DayActivity({required this.gym, required this.photo});
}

DayActivity computeDayActivity({
  required DateTime day, // normalized to midnight
  required DateTime today, // normalized to midnight
  required DateTime trackingStartedAt, // normalized to midnight
  DateTime? trackingEndsAt, // normalized to midnight; the Flow's end date
  required bool gymScheduled,
  required bool photoScheduled,
  required bool hasWorkout,
  required bool hasPhoto,
}) {
  // Days before the app was ever tracking never had a real schedule in
  // effect, so they're not "missed" — just ignored, even if a done event
  // happens to fall on one (e.g. a restored backup with older history).
  // Same for days after the Flow ended — its schedule no longer applies.
  if (day.isBefore(trackingStartedAt) ||
      (trackingEndsAt != null && day.isAfter(trackingEndsAt))) {
    return const DayActivity(
      gym: DayActivityLevel.none,
      photo: DayActivityLevel.none,
    );
  }

  DayActivityLevel levelFor(bool scheduled, bool done) {
    if (!scheduled) return DayActivityLevel.none;
    if (done) return DayActivityLevel.done;
    if (!day.isBefore(today)) {
      return DayActivityLevel.expected; // today or future
    }
    return DayActivityLevel.missed;
  }

  return DayActivity(
    gym: levelFor(gymScheduled, hasWorkout),
    photo: levelFor(photoScheduled, hasPhoto),
  );
}

/// The earliest of: when onboarding finished, the first logged workout,
/// the first captured photo. Falling back to the earliest real activity
/// (rather than just `settings.trackingStartedAt`) means existing users
/// who onboarded before that field existed still see their real history
/// instead of every past day being blanked out. Shared by the calendar
/// grid and the monthly progress ring so both agree on where "the past"
/// stops being ignored.
DateTime resolveTrackingStart({
  required DateTime? trackingStartedAt,
  required Iterable<DateTime> workoutDays,
  required Iterable<DateTime> photoDays,
  required DateTime today, // normalized to midnight, used as the fallback when there's no signal at all
}) {
  final signals = <DateTime>[?trackingStartedAt, ...workoutDays, ...photoDays];
  if (signals.isEmpty) return today;
  return signals.reduce((a, b) => a.isBefore(b) ? a : b);
}

/// Points earned this month against points possible, driving the Timeline
/// stats ring. Every calendar day with at least one scheduled obligation
/// (gym and/or photo) is worth exactly 1 point, regardless of whether it
/// has one or two obligations: a day with only one thing scheduled earns
/// the full point for doing that one thing, while a day with both earns
/// 0.5 per obligation — so doing both on the same day is not worth more
/// than doing the one thing on a single-obligation day. Days before
/// [resolveTrackingStart], after [today], and after [trackingEndsAt] (the
/// Flow's end date) are excluded entirely.
class MonthlyProgress {
  final double earnedPoints;
  final int totalScheduledDays;

  const MonthlyProgress({
    required this.earnedPoints,
    required this.totalScheduledDays,
  });

  double get fraction => totalScheduledDays == 0
      ? 0.0
      : (earnedPoints / totalScheduledDays).clamp(0.0, 1.0);
  int get percent => (fraction * 100).round();
}

MonthlyProgress computeMonthlyProgress({
  required DateTime today, // normalized to midnight
  required DateTime trackingStartedAt, // normalized to midnight, already resolved via resolveTrackingStart
  DateTime? trackingEndsAt, // normalized to midnight; the Flow's end date
  required List<bool> gymWeekdays,
  required List<bool> photoWeekdays,
  required Set<DateTime> workoutDays,
  required Set<DateTime> photoDays,
}) {
  final monthStart = DateTime(today.year, today.month, 1);
  final rangeStart = trackingStartedAt.isAfter(monthStart)
      ? trackingStartedAt
      : monthStart;

  final rangeEnd = trackingEndsAt != null && trackingEndsAt.isBefore(today)
      ? trackingEndsAt
      : today;

  var earned = 0.0;
  var totalDays = 0;

  for (
    var day = rangeStart;
    !day.isAfter(rangeEnd);
    day = day.add(const Duration(days: 1))
  ) {
    final weekdayIndex = day.weekday % 7; // 0=Sunday..6=Saturday
    final gymScheduled = gymWeekdays[weekdayIndex];
    final photoScheduled = photoWeekdays[weekdayIndex];
    if (!gymScheduled && !photoScheduled) continue;

    totalDays++;
    final hasWorkout = workoutDays.contains(day);
    final hasPhoto = photoDays.contains(day);

    if (gymScheduled && photoScheduled) {
      earned += (hasWorkout ? 0.5 : 0.0) + (hasPhoto ? 0.5 : 0.0);
    } else if (gymScheduled) {
      earned += hasWorkout ? 1.0 : 0.0;
    } else {
      earned += hasPhoto ? 1.0 : 0.0;
    }
  }

  return MonthlyProgress(earnedPoints: earned, totalScheduledDays: totalDays);
}
