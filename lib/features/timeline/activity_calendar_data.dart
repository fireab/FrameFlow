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
  required bool gymScheduled,
  required bool photoScheduled,
  required bool hasWorkout,
  required bool hasPhoto,
}) {
  // Days before the app was ever tracking never had a real schedule in
  // effect, so they're not "missed" — just ignored, even if a done event
  // happens to fall on one (e.g. a restored backup with older history).
  if (day.isBefore(trackingStartedAt)) {
    return const DayActivity(gym: DayActivityLevel.none, photo: DayActivityLevel.none);
  }

  DayActivityLevel levelFor(bool scheduled, bool done) {
    if (!scheduled) return DayActivityLevel.none;
    if (done) return DayActivityLevel.done;
    if (!day.isBefore(today)) return DayActivityLevel.expected; // today or future
    return DayActivityLevel.missed;
  }

  return DayActivity(
    gym: levelFor(gymScheduled, hasWorkout),
    photo: levelFor(photoScheduled, hasPhoto),
  );
}
