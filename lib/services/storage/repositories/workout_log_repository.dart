import 'package:objectbox/objectbox.dart';

import '../entities/workout_log_entity.dart';

/// The auditable history backing the milestone lock rule. [currentCount]
/// is always derived from `box.count()` — never a mutable counter that
/// could drift.
class WorkoutLogRepository {
  final Box<WorkoutLogEntity> _box;

  WorkoutLogRepository(Store store) : _box = store.box<WorkoutLogEntity>();

  int currentCount() => _box.count();

  List<WorkoutLogEntity> getAll() => _box.getAll();

  Future<WorkoutLogEntity> logWorkout({DateTime? at}) async {
    final entry = WorkoutLogEntity(loggedAt: at ?? DateTime.now());
    entry.id = _box.put(entry);
    return entry;
  }

  List<WorkoutLogEntity> getAllForBackup() => getAll();

  /// Fresh-install restore (SRS FR-7.4): replaces the entire log history
  /// with what the backup contained.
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
