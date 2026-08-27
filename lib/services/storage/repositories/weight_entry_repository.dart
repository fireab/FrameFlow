import 'package:objectbox/objectbox.dart';

import '../entities/weight_entry_entity.dart';

class WeightEntryRepository {
  final Box<WeightEntryEntity> _box;

  WeightEntryRepository(Store store) : _box = store.box<WeightEntryEntity>();

  Future<WeightEntryEntity> addEntry({
    required double value,
    required String unit,
    DateTime? at,
  }) async {
    final entry = WeightEntryEntity(
      loggedAt: at ?? DateTime.now(),
      value: value,
      unit: unit,
    );
    entry.id = _box.put(entry);
    return entry;
  }

  Future<void> deleteEntry(int id) async => _box.remove(id);

  List<WeightEntryEntity> getAll() => _box.getAll();

  List<WeightEntryEntity> getAllForBackup() => getAll();

  /// Fresh-install restore (SRS FR-7.4): replaces the entire history with
  /// what the backup contained.
  Future<void> restoreAll(List<WeightEntryEntity> entries) async {
    _box.removeAll();
    _box.putMany(entries);
  }

  Stream<List<WeightEntryEntity>> watchAll() {
    return _box.query().watch(triggerImmediately: true).map((q) => q.find());
  }
}
