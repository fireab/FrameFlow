import '../../../objectbox.g.dart';
import '../../flows/flow_status.dart';
import '../entities/flow_entity.dart';

/// Every Flow the user has run, oldest first. At most one is Active or
/// Upcoming at any time ([getCurrent]); the rest are history.
class FlowRepository {
  final Box<FlowEntity> _box;

  FlowRepository(Store store) : _box = store.box<FlowEntity>();

  Future<int> insert(FlowEntity flow) async => _box.put(flow);

  Future<void> update(FlowEntity flow) async => _box.put(flow);

  FlowEntity? getById(int id) => _box.get(id);

  bool remove(int id) => _box.remove(id);

  int count() => _box.count();

  List<FlowEntity> getAll() =>
      _box.query().order(FlowEntity_.startDate).build().find();

  /// The Active or Upcoming Flow, if any — what Camera, Timeline and
  /// reminders follow.
  FlowEntity? getCurrent(DateTime today) {
    for (final flow in getAll().reversed) {
      if (isCurrentFlow(flow, today)) return flow;
    }
    return null;
  }

  /// The Flow that started most recently, whatever its status — what the
  /// Timeline falls back to when nothing is current.
  FlowEntity? getLatest() {
    final all = getAll();
    return all.isEmpty ? null : all.last;
  }

  /// Fresh-install restore: replaces every Flow with the backed-up ones,
  /// given keyed by their id in the backup, and returns backup id → new
  /// id for re-linking photos and check-ins.
  Future<Map<int, int>> restoreAll(Map<int, FlowEntity> byBackupId) async {
    _box.removeAll();
    return {
      for (final entry in byBackupId.entries)
        entry.key: _box.put(entry.value..id = 0),
    };
  }

  Stream<List<FlowEntity>> watchAll() {
    return _box
        .query()
        .order(FlowEntity_.startDate)
        .watch(triggerImmediately: true)
        .map((q) => q.find());
  }
}
