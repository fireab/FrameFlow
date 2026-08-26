import '../../services/storage/entities/photo_entity.dart';
import '../../services/storage/entities/settings_entity.dart';
import '../../services/storage/entities/workout_log_entity.dart';

List<PhotoEntity> unlockedPhotos(List<PhotoEntity> photos) =>
    photos.where((p) => !p.isLocked).toList();

/// One calendar day's worth of photos within an (already chronologically
/// ordered) unlocked-photos list, as indices into that list — the day
/// picker groups by this instead of listing every photo individually, so
/// "Day 1" doesn't repeat once per photo when [SettingsEntity.maxPhotosPerDay]
/// allows more than one capture a day.
class DayGroup {
  final DateTime day;
  final List<int> photoIndices;

  const DayGroup({required this.day, required this.photoIndices});
}

/// Groups [unlocked] (assumed sorted by `capturedAt`) by calendar date, in
/// chronological order — each group's `photoIndices` stay in that same
/// chronological order.
List<DayGroup> groupUnlockedByDay(List<PhotoEntity> unlocked) {
  final indicesByDay = <DateTime, List<int>>{};
  for (var i = 0; i < unlocked.length; i++) {
    final c = unlocked[i].capturedAt;
    final day = DateTime(c.year, c.month, c.day);
    indicesByDay.putIfAbsent(day, () => []).add(i);
  }
  final sortedDays = indicesByDay.keys.toList()..sort();
  return [for (final day in sortedDays) DayGroup(day: day, photoIndices: indicesByDay[day]!)];
}

/// Consecutive days (ending today or yesterday — a missed day today
/// doesn't erase yesterday's streak until tomorrow) with at least one
/// workout log entry.
int computeStreak(List<WorkoutLogEntity> logs) {
  final days = logs.map((l) => DateTime(l.loggedAt.year, l.loggedAt.month, l.loggedAt.day)).toSet();
  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);

  var cursor = days.contains(todayDate) ? todayDate : todayDate.subtract(const Duration(days: 1));
  if (!days.contains(cursor)) return 0;

  var streak = 0;
  while (days.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

/// One bool per day for the last 7 days (oldest first), true if a workout
/// was logged that day — drives the week-activity bar chart.
List<bool> computeWeekActivity(List<WorkoutLogEntity> logs) {
  final days = logs.map((l) => DateTime(l.loggedAt.year, l.loggedAt.month, l.loggedAt.day)).toSet();
  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  // DateTime.weekday is 1=Monday..7=Sunday, so this lands on the Monday
  // that starts the current calendar week, keeping index 0..6 aligned to
  // the widget's fixed Mon..Sun labels regardless of which day it is today.
  final mondayOfThisWeek = todayDate.subtract(Duration(days: todayDate.weekday - 1));
  return List.generate(7, (i) {
    final day = mondayOfThisWeek.add(Duration(days: i));
    return days.contains(day);
  });
}

int milestoneGoal(SettingsEntity settings) => settings.lockRuleMilestoneThreshold ?? 12;

String nextUnlockText(List<PhotoEntity> photos) {
  final lockedDaysLeft = photos
      .where((p) => p.isLocked && p.unlockDate != null)
      .map((p) => p.unlockDate!.difference(DateTime.now()).inDays + 1)
      .where((d) => d > 0)
      .toList();
  if (lockedDaysLeft.isEmpty) return 'All set';
  lockedDaysLeft.sort();
  return '${lockedDaysLeft.first}d';
}

String photoCountText(List<PhotoEntity> photos) {
  final unlocked = unlockedPhotos(photos).length;
  return '${photos.length} photos · $unlocked unlocked';
}
