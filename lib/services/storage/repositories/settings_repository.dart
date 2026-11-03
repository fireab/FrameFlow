import 'package:objectbox/objectbox.dart';

import '../entities/settings_entity.dart';

/// Wraps the single [SettingsEntity] singleton row. There is intentionally
/// no query builder here — one row, whatever id ObjectBox assigned it.
/// Never hardcode that id: ObjectBox rejects an explicit non-zero id on a
/// box's very first insert (it hasn't been claimed by the box's own
/// auto-increment sequence yet), so every write here looks up the real
/// existing row's id first and only falls back to auto-assign (id 0) when
/// none exists yet.
class SettingsRepository {
  final Box<SettingsEntity> _box;

  SettingsRepository(Store store) : _box = store.box<SettingsEntity>();

  SettingsEntity getOrCreate() {
    final existing = _box.getAll();
    if (existing.isNotEmpty) return _normalized(existing.first);
    final fresh = SettingsEntity()..id = 0;
    fresh.id = _box.put(fresh);
    return fresh;
  }

  /// Rows persisted before a field existed load with that field's raw
  /// zero value, not the constructor's default — a plain int field like
  /// `maxPhotosPerDay` deserializes as `0` for any row saved before this
  /// field was added, not the `1` the constructor default would suggest.
  /// Self-heal on read so existing users don't silently get locked out of
  /// capturing (`0 >= 0` would block every photo).
  SettingsEntity _normalized(SettingsEntity settings) {
    var dirty = false;
    if (settings.maxPhotosPerDay < 1) {
      settings.maxPhotosPerDay = 1;
      dirty = true;
    }
    if (settings.appLockGracePeriodMinutes < 1) {
      settings.appLockGracePeriodMinutes = 2;
      dirty = true;
    }
    if (settings.weightUnit != 'kg' && settings.weightUnit != 'lb') {
      settings.weightUnit = 'kg';
      dirty = true;
    }
    if (settings.cameraTimerSeconds < 0 || settings.cameraTimerSeconds > 10) {
      settings.cameraTimerSeconds = 0;
      dirty = true;
    }
    if (dirty) _box.put(settings);
    return settings;
  }

  Future<void> save(SettingsEntity settings) async {
    final existing = _box.getAll();
    settings.id = existing.isNotEmpty ? existing.first.id : 0;
    _box.put(settings);
  }

  Stream<SettingsEntity> watch() {
    return _box.query().watch(triggerImmediately: true).map((q) {
      final found = q.find().firstOrNull;
      return found != null ? _normalized(found) : getOrCreate();
    });
  }

  Future<void> replaceForRestore(SettingsEntity settings) => save(settings);
}
