import '../../../objectbox.g.dart';

import '../../../core/utils/workout_checkin_status.dart';
import '../entities/workout_log_entity.dart';

/// The auditable history backing the milestone lock rule. [currentCount]
/// is always derived from `box.count()` — never a mutable counter that
/// could drift.
class WorkoutLogRepository {
  final Box<WorkoutLogEntity> _box;

  WorkoutLogRepository(Store store) : _box = store.box<WorkoutLogEntity>();

  int currentCount() => _box.count();

  List<WorkoutLogEntity> getAll() => _box.getAll();

  /// One check-in per calendar day — multiple taps in a row (accidental or
  /// otherwise) shouldn't be able to inflate the milestone count, since a
  /// milestone threshold is meant to represent that many separate days of
  /// working out, not that many button presses. Returns `null` without
  /// writing anything if [at] (defaulting to now) already has an entry, so
  /// callers can tell a genuine write from a no-op.
  Future<WorkoutLogEntity?> logWorkout({DateTime? at, int flowId = 0}) async {
    final loggedAt = at ?? DateTime.now();
    if (_entryOn(loggedAt) != null) return null;
    final entry = WorkoutLogEntity(loggedAt: loggedAt, flowId: flowId);
    entry.id = _box.put(entry);
    return entry;
  }

  /// Today's entry, if any — used both to render the check-in button's
  /// state and as the target for [undoTodaysEntry].
  WorkoutLogEntity? getTodaysEntry() => _entryOn(DateTime.now());

  /// Reverses a wrong tap — only within [workoutUndoWindow] of logging, so
  /// this can't turn into a way to retroactively edit history. Returns
  /// `false` (without deleting anything) if there's no entry for today or
  /// the window has already passed.
  Future<bool> undoTodaysEntry() async {
    final entry = getTodaysEntry();
    if (entry == null) return false;
    if (DateTime.now().difference(entry.loggedAt) > workoutUndoWindow) {
      return false;
    }
    _box.remove(entry.id);
    return true;
  }

  WorkoutLogEntity? _entryOn(DateTime day) {
    for (final entry in _box.getAll()) {
      if (_isSameDay(entry.loggedAt, day)) return entry;
    }
    return null;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<WorkoutLogEntity> getAllForBackup() => getAll();

  /// Moves every check-in not yet tied to a Flow into [flowId]. Returns how
  /// many were updated.
  int assignUntaggedToFlow(int flowId) {
    final untagged = _box
        .query(WorkoutLogEntity_.flowId.equals(0))
        .build()
        .find();
    for (final entry in untagged) {
      entry.flowId = flowId;
    }
    _box.putMany(untagged);
    return untagged.length;
  }

  /// Fresh-install restore (SRS FR-7.4): replaces the entire log history
  /// with what the backup contained. Bypasses the one-per-day gate on
  /// purpose — a backup taken before this rule existed may legitimately
  /// contain more than one entry for the same day, and restore must
  /// reproduce exactly what was backed up, not filter it.
  Future<void> restoreAll(List<WorkoutLogEntity> entries) async {
    _box.removeAll();
    _box.putMany(entries);
  }

  Stream<int> watchCount() {
    return _box.query().watch(triggerImmediately: true).map((q) => q.count());
  }

  Stream<List<WorkoutLogEntity>> watchAll() {
    return _box.query().watch(triggerImmediately: true).map((q) => q.find());
  }
}
