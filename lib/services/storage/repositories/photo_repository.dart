import '../../../objectbox.g.dart';
import '../entities/photo_entity.dart';

/// FR-5.2's exact query shape (`isUploaded == false`) expressed as a typed
/// ObjectBox query, plus a reactive stream the UI layer watches directly
/// instead of holding its own copy of the photo list.
class PhotoRepository {
  final Box<PhotoEntity> _box;

  PhotoRepository(Store store) : _box = store.box<PhotoEntity>();

  Future<int> insert(PhotoEntity photo) async => _box.put(photo);

  Future<void> update(PhotoEntity photo) async => _box.put(photo);

  PhotoEntity? getById(int id) => _box.get(id);

  List<PhotoEntity> getAll() =>
      _box.query().order(PhotoEntity_.capturedAt).build().find();

  /// FR-5.2: rows pending upload whose backoff window (if any) has elapsed.
  List<PhotoEntity> getPendingUploads() {
    final now = DateTime.now();
    return _box
        .query(PhotoEntity_.isUploaded.equals(false))
        .build()
        .find()
        .where((p) => p.nextAttemptAt == null || !p.nextAttemptAt!.isAfter(now))
        .toList();
  }

  List<PhotoEntity> getUnlocked() =>
      getAll().where((p) => !p.isLocked).toList();

  List<PhotoEntity> getLockedMilestonePhotos() => _box
      .query(PhotoEntity_.lockRuleTypeSnapshot.equals('milestone'))
      .build()
      .find()
      .where((p) => p.unlockDate == null)
      .toList();

  /// Reactive stream of the full photo list, ordered by capture date — the
  /// UI's Timeline/Gallery/Compare/Slideshow view-models watch this rather
  /// than mutating a local copy.
  Stream<List<PhotoEntity>> watchAll() {
    return _box
        .query()
        .order(PhotoEntity_.capturedAt)
        .watch(triggerImmediately: true)
        .map((q) => q.find());
  }

  int count() => _box.count();

  List<PhotoEntity> getByFlow(int flowId) => _box
      .query(PhotoEntity_.flowId.equals(flowId))
      .order(PhotoEntity_.capturedAt)
      .build()
      .find();

  /// Moves every photo not yet tied to a Flow into [flowId]. Returns how
  /// many were updated.
  int assignUntaggedToFlow(int flowId) {
    final untagged = _box.query(PhotoEntity_.flowId.equals(0)).build().find();
    for (final photo in untagged) {
      photo.flowId = flowId;
    }
    _box.putMany(untagged);
    return untagged.length;
  }

  /// How many photos were captured on [day]'s calendar date — backs the
  /// configurable daily photo limit enforced by `CaptureFlowService`.
  int countCapturedOn(DateTime day) {
    final startOfDay = DateTime(day.year, day.month, day.day);
    final startOfNextDay = startOfDay.add(const Duration(days: 1));
    return _box
        .query(
          PhotoEntity_.capturedAt
              .greaterOrEqualDate(startOfDay)
              .and(PhotoEntity_.capturedAt.lessThanDate(startOfNextDay)),
        )
        .build()
        .count();
  }

  /// FR-7.1: photo rows for backup, deliberately excluding [localPath]
  /// (device-specific, meaningless post-reinstall).
  List<PhotoEntity> getAllForBackup() => getAll();

  /// Fresh-install restore (SRS FR-7.4): replaces all rows with what the
  /// backup contained (each with `localPath == null` — unlocked ones are
  /// fetched from Telegram on demand).
  Future<void> restoreAll(List<PhotoEntity> entries) async {
    _box.removeAll();
    _box.putMany(entries);
  }
}
