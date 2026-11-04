import '../storage/entities/photo_entity.dart';
import '../storage/entities/settings_entity.dart';
import '../storage/repositories/photo_repository.dart';
import '../storage/repositories/workout_log_repository.dart';

/// The three lock-rule types from SRS FR-2.3, exposed as pure functions
/// wherever possible so they're trivially unit-testable in isolation from
/// ObjectBox.
enum LockRuleType { fixedDuration, fixedDate, milestone }

extension LockRuleTypeSnapshot on LockRuleType {
  String get snapshotValue => switch (this) {
    LockRuleType.fixedDuration => 'fixedDuration',
    LockRuleType.fixedDate => 'fixedDate',
    LockRuleType.milestone => 'milestone',
  };

  static LockRuleType fromSnapshot(String value) => switch (value) {
    'fixedDuration' => LockRuleType.fixedDuration,
    'fixedDate' => LockRuleType.fixedDate,
    'milestone' => LockRuleType.milestone,
    _ => throw ArgumentError('Unknown lock rule snapshot: $value'),
  };
}

/// `PhotoEntity.lockRuleTypeSnapshot` for a photo that unlocks on its
/// Flow's next reveal date (`reveal_dates.dart`) rather than one of the
/// [LockRuleType] rules above, which only pre-Flows plans still use.
const String revealLockRuleSnapshot = 'reveal';

/// Day-of-month presets shown in the UI, in the exact order the prototype
/// defines them: 1st / 15th / Last day.
const List<int?> fixedDateDayOfMonthPresets = [1, 15, null]; // null = last day

class UnlockRuleEngine {
  final PhotoRepository _photoRepository;
  final WorkoutLogRepository _workoutLogRepository;

  /// Called synchronously whenever [reevaluateMilestones] newly unlocks a
  /// photo — wired to `NotificationService.showImmediateUnlockAlert` once
  /// notifications exist (phase 4). Kept as a callback so this engine has
  /// no dependency on the notification plugin.
  void Function(PhotoEntity photo)? onMilestoneUnlocked;

  UnlockRuleEngine(this._photoRepository, this._workoutLogRepository);

  /// Computes the unlock date at capture time for duration/date rules.
  /// Returns null for the milestone rule — there is no timestamp to
  /// compute until the qualifying workout count is actually reached.
  DateTime? computeUnlockDate({
    required DateTime capturedAt,
    required SettingsEntity settings,
  }) {
    final type = LockRuleTypeSnapshot.fromSnapshot(settings.lockRuleType);
    switch (type) {
      case LockRuleType.fixedDuration:
        final days = settings.lockRuleFixedDurationDays ?? 30;
        return capturedAt.add(Duration(days: days));
      case LockRuleType.fixedDate:
        final presetIndex = settings.lockRuleFixedDayOfMonthPresetIndex ?? 0;
        return _nextDayOfMonthAfter(capturedAt, presetIndex);
      case LockRuleType.milestone:
        return null;
    }
  }

  DateTime _nextDayOfMonthAfter(DateTime from, int presetIndex) {
    final targetDay = fixedDateDayOfMonthPresets[presetIndex];
    DateTime candidateForMonth(int year, int month) {
      final lastDay = DateTime(year, month + 1, 0).day;
      final day = targetDay == null ? lastDay : targetDay.clamp(1, lastDay);
      return DateTime(year, month, day);
    }

    var candidate = candidateForMonth(from.year, from.month);
    if (!candidate.isAfter(from)) {
      final nextMonth = from.month == 12 ? 1 : from.month + 1;
      final nextYear = from.month == 12 ? from.year + 1 : from.year;
      candidate = candidateForMonth(nextYear, nextMonth);
    }
    return candidate;
  }

  bool isUnlocked(PhotoEntity photo) =>
      photo.unlockDate != null && !photo.unlockDate!.isAfter(DateTime.now());

  /// Runs on every `WorkoutLogRepository.logWorkout()` call. Any milestone
  /// photo whose threshold is now met gets `unlockDate = now()` written
  /// immediately, and [onMilestoneUnlocked] is invoked for it.
  Future<void> reevaluateMilestones() async {
    final currentCount = _workoutLogRepository.currentCount();
    final locked = _photoRepository.getLockedMilestonePhotos();
    for (final photo in locked) {
      final threshold = photo.milestoneThresholdSnapshot ?? 0;
      if (photo.workoutCountAtCapture + threshold <= currentCount) {
        photo.unlockDate = DateTime.now();
        await _photoRepository.update(photo);
        onMilestoneUnlocked?.call(photo);
      }
    }
  }
}
