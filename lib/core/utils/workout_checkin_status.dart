/// How long after logging today's workout the check-in can still be
/// undone — long enough to fix a wrong tap, short enough that it can't
/// become a way to edit history after the fact.
const Duration workoutUndoWindow = Duration(minutes: 15);

enum WorkoutCheckinStatus {
  /// Nothing logged yet today — tapping the button logs it.
  notLoggedToday,

  /// Logged today, still inside [workoutUndoWindow] — tapping undoes it.
  loggedUndoable,

  /// Logged today, past [workoutUndoWindow] — locked in, tapping does
  /// nothing (or surfaces "already logged today").
  loggedLocked,
}

WorkoutCheckinStatus computeWorkoutCheckinStatus({
  required DateTime? todaysLoggedAt,
  required DateTime now,
}) {
  if (todaysLoggedAt == null) return WorkoutCheckinStatus.notLoggedToday;
  return now.difference(todaysLoggedAt) <= workoutUndoWindow
      ? WorkoutCheckinStatus.loggedUndoable
      : WorkoutCheckinStatus.loggedLocked;
}
